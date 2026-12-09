import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// Ajustes de conexión de la app. Los tokens son secretos: nunca se escriben
/// en logs, mensajes ni [toString].
class AppSettings {
  final String apiUrl, ownerToken, accountantToken;

  const AppSettings({
    required this.apiUrl,
    required this.ownerToken,
    required this.accountantToken,
  });

  /// Valores de compilación (--dart-define).
  static const AppSettings buildDefaults = AppSettings(
    apiUrl: String.fromEnvironment(
      'API_URL',
      defaultValue: 'http://localhost:8080',
    ),
    ownerToken: String.fromEnvironment('OWNER_TOKEN'),
    accountantToken: String.fromEnvironment('ACCOUNTANT_TOKEN'),
  );

  String tokenFor(String role) =>
      role == 'owner' ? ownerToken : accountantToken;

  @override
  String toString() => 'AppSettings(apiUrl: $apiUrl, tokens: ocultos)';
}

/// Guarda los ajustes. Sin nada guardado, [load] devuelve [defaults] campo a
/// campo.
abstract class SettingsStore {
  SettingsStore({this.defaults = AppSettings.buildDefaults});

  final AppSettings defaults;

  Future<AppSettings> load();
  Future<void> save(AppSettings settings);

  /// Borra lo guardado; el siguiente [load] devuelve [defaults].
  Future<void> reset();
}

/// Almacén para pruebas: no toca el disco.
class MemorySettingsStore extends SettingsStore {
  MemorySettingsStore({super.defaults});

  AppSettings? _saved;

  @override
  Future<AppSettings> load() async => _saved ?? defaults;

  @override
  Future<void> save(AppSettings settings) async => _saved = settings;

  @override
  Future<void> reset() async => _saved = null;
}

/// URL en shared_preferences; tokens en el almacén seguro del sistema.
class SecureSettingsStore extends SettingsStore {
  SecureSettingsStore({
    super.defaults,
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _secure = storage;

  static const _urlKey = 'api_url';
  static const _ownerKey = 'owner_token';
  static const _accountantKey = 'accountant_token';

  final FlutterSecureStorage _secure;

  @override
  Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      apiUrl: prefs.getString(_urlKey) ?? defaults.apiUrl,
      ownerToken: await _read(_ownerKey) ?? defaults.ownerToken,
      accountantToken: await _read(_accountantKey) ?? defaults.accountantToken,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_urlKey, settings.apiUrl);
    await _secure.write(key: _ownerKey, value: settings.ownerToken);
    await _secure.write(key: _accountantKey, value: settings.accountantToken);
  }

  @override
  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_urlKey);
    await _secure.delete(key: _ownerKey);
    await _secure.delete(key: _accountantKey);
  }

  /// Un almacén ilegible (por ejemplo, tras restaurar una copia) se trata como
  /// vacío; el error puede traer detalles internos, así que no se propaga.
  Future<String?> _read(String key) async {
    try {
      return await _secure.read(key: key);
    } catch (_) {
      return null;
    }
  }
}

/// Mensaje de error o null si la URL es válida (http/https, con host, sin
/// espacios). Los espacios en los extremos se ignoran.
String? validateApiUrl(String? value) {
  final v = (value ?? '').trim();
  if (v.isEmpty) return 'Escribe la URL del servidor.';
  if (v.contains(RegExp(r'\s'))) return 'La URL no debe tener espacios.';
  final uri = Uri.tryParse(v);
  final ok =
      uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
  return ok ? null : 'Usa una URL http:// o https:// con servidor.';
}

/// Los tokens pueden quedar vacíos (sin configurar), pero no llevar espacios.
String? validateToken(String? value) {
  final v = (value ?? '').trim();
  if (v.contains(RegExp(r'\s'))) return 'El token no debe tener espacios.';
  return null;
}

typedef ClientBuilder = ApiClient Function(String baseUrl, String token);

ApiClient _defaultClientBuilder(String baseUrl, String token) =>
    ApiClient(baseUrl: baseUrl, token: token);

/// Mantiene los ajustes vigentes y construye los [ApiClient] por rol.
class SettingsController extends ChangeNotifier {
  SettingsController({
    required this.store,
    ClientBuilder clientBuilder = _defaultClientBuilder,
  }) : _builder = clientBuilder,
       _settings = store.defaults;

  final SettingsStore store;
  final ClientBuilder _builder;
  final Map<String, ApiClient> _clients = {};

  AppSettings _settings;
  bool _loaded = false;

  AppSettings get settings => _settings;
  bool get loaded => _loaded;

  /// Cliente con la URL y el token vigentes, sin guardar nada. Sirve también
  /// para probar valores todavía no guardados.
  ApiClient buildClient(String baseUrl, String token) =>
      _builder(baseUrl, token);

  ApiClient clientFor(String role) => _clients.putIfAbsent(
    role,
    () => _builder(_settings.apiUrl, _settings.tokenFor(role)),
  );

  bool tokenMissing(String role) => _settings.tokenFor(role).isEmpty;

  Future<void> load() async {
    _apply(await store.load());
    _loaded = true;
    notifyListeners();
  }

  Future<void> save(AppSettings settings) async {
    final clean = AppSettings(
      apiUrl: settings.apiUrl.trim(),
      ownerToken: settings.ownerToken.trim(),
      accountantToken: settings.accountantToken.trim(),
    );
    await store.save(clean);
    _apply(clean);
    notifyListeners();
  }

  Future<void> reset() async {
    await store.reset();
    _apply(await store.load());
    notifyListeners();
  }

  void _apply(AppSettings s) {
    _settings = s;
    _clients.clear();
  }
}

/// Expone el [SettingsController] a las pantallas.
class SettingsScope extends InheritedNotifier<SettingsController> {
  const SettingsScope({
    super.key,
    required SettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  static SettingsController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'Falta un SettingsScope sobre este contexto.');
    return scope!.notifier!;
  }
}
