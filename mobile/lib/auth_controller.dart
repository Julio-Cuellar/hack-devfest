import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_client.dart';
import 'models.dart';

/// Estado de la sesión de la app.
enum AuthStatus { restoring, signedOut, signedIn, demo }

/// Guarda la sesión entre arranques. El token es un secreto.
abstract class SessionStore {
  Future<AuthSession?> load();
  Future<void> save(AuthSession s);
  Future<void> clear();
}

/// Almacén para pruebas: no toca el disco.
class MemorySessionStore implements SessionStore {
  MemorySessionStore([this._saved]);

  AuthSession? _saved;

  @override
  Future<AuthSession?> load() async => _saved;

  @override
  Future<void> save(AuthSession s) async => _saved = s;

  @override
  Future<void> clear() async => _saved = null;
}

/// Token y usuario en el almacén seguro del sistema. Un contenido ilegible
/// se trata como «sin sesión»; el error puede traer detalles internos, así
/// que no se propaga ni se escribe en logs.
class SecureSessionStore implements SessionStore {
  SecureSessionStore({
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _secure = storage;

  static const _key = 'auth_session';

  final FlutterSecureStorage _secure;

  @override
  Future<AuthSession?> load() async {
    try {
      final raw = await _secure.read(key: _key);
      if (raw == null || raw.isEmpty) return null;
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      return AuthSession.fromJson(Map<String, dynamic>.from(json));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> save(AuthSession s) =>
      _secure.write(key: _key, value: jsonEncode(s.toJson()));

  @override
  Future<void> clear() => _secure.delete(key: _key);
}

/// Mantiene la sesión de la persona: restaura la guardada, entra, sale y
/// reacciona cuando el servidor la da por terminada.
class AuthController extends ChangeNotifier {
  AuthController({
    required SessionStore store,
    required ApiClient Function(String token) clientFor,
  }) : _store = store, // ignore: prefer_initializing_formals
       _clientFor = clientFor; // ignore: prefer_initializing_formals

  static const sessionEndedNotice =
      'Tu sesión terminó. Inicia sesión de nuevo.';

  final SessionStore _store;
  final ApiClient Function(String token) _clientFor;

  AuthStatus _status = AuthStatus.restoring;
  AuthSession? _session;
  Session? _profile;
  ApiClient? _api;
  String? _notice;
  bool _disposed = false;
  int _epoch = 0; // cada cambio de estado lo invalida

  AuthStatus get status => _status;
  AuthSession? get session => _session;
  AuthUser? get user => _session?.user;

  /// Rol y permisos confirmados por el servidor (`me()`), si ya se tienen.
  Session? get profile => _profile;

  /// El dueño de la empresa. El rol confirmado por el servidor (`me()`) manda
  /// sobre el de la sesión guardada.
  bool get isOwner => (_profile?.role ?? _session?.user.role) == 'owner';

  /// Si la persona puede usar la función [grant]. Sin sesión, nunca. Solo
  /// decide qué se muestra: el servidor vuelve a comprobarlo en cada petición.
  bool can(String grant) {
    final session = _session;
    if (session == null) return false;
    if (isOwner) return true;
    return (_profile?.grants ?? session.grants).contains(grant);
  }

  /// Cliente con el token de la sesión; nulo sin sesión.
  ApiClient? get api {
    final s = _session;
    if (s == null) return null;
    return _api ??= _clientFor(s.token);
  }

  /// Aviso pendiente para la pantalla de inicio de sesión.
  String? get notice => _notice;

  void clearNotice() => _notice = null;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  void _set(
    AuthStatus status, {
    AuthSession? session,
    Session? profile,
    String? notice,
  }) {
    _epoch++;
    _status = status;
    _session = session;
    _profile = profile;
    _api = null;
    _notice = notice;
  }

  Future<void> _forget() async {
    try {
      await _store.clear();
    } catch (_) {
      // Un almacén que falla no debe impedir salir.
    }
  }

  /// Recupera la sesión guardada y la valida con el servidor.
  Future<void> restore() async {
    final epoch = _epoch;
    AuthSession? saved;
    try {
      saved = await _store.load();
    } catch (_) {
      saved = null;
    }
    if (epoch != _epoch) return;
    if (saved == null) {
      _set(AuthStatus.signedOut);
      return _notify();
    }
    if (saved.isExpired) {
      await _forget();
      if (epoch != _epoch) return;
      _set(AuthStatus.signedOut);
      return _notify();
    }
    Session? profile;
    try {
      profile = await _clientFor(saved.token).me();
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await _forget();
        if (epoch != _epoch) return;
        _set(AuthStatus.signedOut);
        return _notify();
      }
      // Sin conexión o servidor caído: la sesión no se pierde por eso.
    } catch (_) {
      // Igual: solo un 401 cierra la sesión.
    }
    if (epoch != _epoch) return;
    var current = saved;
    if (profile != null) {
      // El servidor manda: organización y permisos pueden haber cambiado.
      current = _refreshed(saved, profile);
      try {
        await _store.save(current);
      } catch (_) {
        // Un almacén que falla no debe impedir entrar.
      }
      if (epoch != _epoch) return;
    }
    _set(AuthStatus.signedIn, session: current, profile: profile);
    _notify();
  }

  /// [saved] con la organización y los permisos que confirma [profile].
  AuthSession _refreshed(AuthSession saved, Session profile) {
    final orgId = profile.organizationId;
    final previous = saved.organization;
    return saved.copyWith(
      grants: profile.grants,
      organization: orgId == null || orgId == previous?.id
          ? previous
          : Organization(id: orgId, name: ''),
    );
  }

  /// Guarda la sesión recién creada y entra.
  Future<void> signIn(AuthSession s) async {
    _set(AuthStatus.signedIn, session: s);
    final epoch = _epoch;
    try {
      await _store.save(s);
    } catch (_) {
      // La sesión sigue en memoria aunque no se pueda guardar.
    }
    if (epoch != _epoch) return;
    _notify();
  }

  /// Cierra la sesión: avisa al servidor sin depender de él y siempre limpia.
  Future<void> signOut() async {
    final session = _session;
    if (_status != AuthStatus.signedIn || session == null) return;
    final api = this.api!;
    _set(AuthStatus.signedOut);
    _notify();
    final server = api.logout().catchError((Object _) {});
    await _forget();
    await server;
  }

  /// El servidor rechazó el token de la sesión (vencida o revocada).
  void handleUnauthorized() {
    if (_status != AuthStatus.signedIn) return;
    _set(AuthStatus.signedOut, notice: sessionEndedNotice);
    _notify();
    unawaited(_forget());
  }

  void enterDemo() {
    if (_status == AuthStatus.signedIn) return;
    _set(AuthStatus.demo);
    _notify();
  }

  void exitDemo() {
    if (_status != AuthStatus.demo) return;
    _set(AuthStatus.signedOut);
    _notify();
  }
}
