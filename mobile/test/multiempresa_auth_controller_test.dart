import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/auth_controller.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/models.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> fx(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync())
        as Map<String, dynamic>;

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _Store implements SessionStore {
  _Store([this.saved]);

  AuthSession? saved;
  int saves = 0;
  bool failSave = false;

  @override
  Future<AuthSession?> load() async => saved;

  @override
  Future<void> save(AuthSession s) async {
    saves++;
    if (failSave) throw StateError('no se pudo guardar');
    saved = s;
  }

  @override
  Future<void> clear() async => saved = null;
}

AuthController _make(
  _Store store,
  http.Response Function(http.Request) handler,
) {
  late final AuthController auth;
  auth = AuthController(
    store: store,
    clientFor: (token) => ApiClient(
      baseUrl: 'http://localhost:8080',
      token: token,
      httpClient: MockClient((req) async => handler(req)),
      onUnauthorized: () => auth.handleUnauthorized(),
    ),
  );
  addTearDown(auth.dispose);
  return auth;
}

AuthSession _saved(String file) => AuthSession.fromJson(fx(file));

void main() {
  group('restore refresca organización y permisos con GET /api/me', () {
    test('los grants del servidor reemplazan a los guardados', () async {
      // Guardada con dos permisos; el dueño le dio otro mientras tanto.
      final saved = _saved('mt_auth_session_accountant.json');
      final me = fx('mt_me_accountant.json')
        ..['grants'] = ['suppliers.read', 'orders.read', 'advisor.use'];
      final store = _Store(saved);
      final auth = _make(store, (_) => _json(me, 200));
      await auth.restore();
      expect(auth.status, AuthStatus.signedIn);
      expect(auth.session!.grants, {
        'suppliers.read',
        'orders.read',
        'advisor.use',
      });
      expect(auth.can(Grants.advisorUse), isTrue);
      expect(auth.can(Grants.ordersCreate), isFalse);
    });

    test('un permiso revocado desaparece al restaurar', () async {
      final saved = _saved('mt_auth_session_accountant.json');
      final me = fx('mt_me_accountant.json')..['grants'] = ['orders.read'];
      final auth = _make(_Store(saved), (_) => _json(me, 200));
      await auth.restore();
      expect(auth.can(Grants.suppliersRead), isFalse);
      expect(auth.can(Grants.ordersRead), isTrue);
    });

    test(
      'la organización se actualiza y la sesión refrescada se guarda',
      () async {
        final saved = _saved('mt_auth_session_accountant.json');
        final me = fx('mt_me_accountant.json')
          ..['organizationId'] = 'org-nueva'
          ..['grants'] = ['orders.read'];
        final store = _Store(saved);
        final auth = _make(store, (_) => _json(me, 200));
        await auth.restore();
        expect(auth.session!.organization?.id, 'org-nueva');
        expect(store.saves, 1);
        expect(store.saved!.grants, {'orders.read'});
        expect(store.saved!.token, saved.token);
      },
    );

    test('si la organización no cambia se conserva su nombre', () async {
      final saved = _saved('mt_auth_session_accountant.json');
      final auth = _make(
        _Store(saved),
        (_) => _json(fx('mt_me_accountant.json'), 200),
      );
      await auth.restore();
      expect(auth.session!.organization?.name, 'Dueña Demo');
    });

    test('un almacén que no guarda no impide entrar', () async {
      final store = _Store(_saved('mt_auth_session_accountant.json'))
        ..failSave = true;
      final auth = _make(store, (_) => _json(fx('mt_me_accountant.json'), 200));
      await auth.restore();
      expect(auth.status, AuthStatus.signedIn);
    });

    test('401 del servidor vuelve al inicio de sesión', () async {
      final auth = _make(
        _Store(_saved('mt_auth_session_accountant.json')),
        (_) => _json({
          'error': {'code': 'unauthorized', 'message': 'Sesión vencida.'},
        }, 401),
      );
      await auth.restore();
      expect(auth.status, AuthStatus.signedOut);
      expect(auth.session, isNull);
      expect(auth.can(Grants.ordersRead), isFalse);
    });

    test('sin red se conservan los permisos guardados', () async {
      final auth = _make(
        _Store(_saved('mt_auth_session_accountant.json')),
        (_) => throw const SocketException('sin red'),
      );
      await auth.restore();
      expect(auth.status, AuthStatus.signedIn);
      expect(auth.can(Grants.suppliersRead), isTrue);
      expect(auth.can(Grants.ordersCreate), isFalse);
    });
  });

  group('can e isOwner', () {
    test('sin sesión no se puede nada y no es dueño', () {
      final auth = _make(_Store(), (_) => _json({}, 500));
      expect(auth.isOwner, isFalse);
      for (final g in Grants.all) {
        expect(auth.can(g), isFalse, reason: g);
      }
    });

    test('contador: solo lo concedido', () async {
      final auth = _make(_Store(), (_) => _json({}, 500));
      await auth.signIn(_saved('mt_auth_session_accountant.json'));
      expect(auth.isOwner, isFalse);
      expect(auth.can(Grants.suppliersRead), isTrue);
      expect(auth.can(Grants.suppliersCreate), isFalse);
    });

    test('dueño: todo, aunque no traiga grants', () async {
      final auth = _make(_Store(), (_) => _json({}, 500));
      final json = fx('mt_auth_session_owner.json')..remove('grants');
      await auth.signIn(AuthSession.fromJson(json));
      expect(auth.isOwner, isTrue);
      for (final g in Grants.all) {
        expect(auth.can(g), isTrue, reason: g);
      }
    });

    test('el rol confirmado por el servidor manda sobre el guardado', () async {
      // Guardado como contador, el servidor lo confirma dueño.
      final me = fx('mt_me_owner.json');
      final auth = _make(
        _Store(_saved('mt_auth_session_accountant.json')),
        (_) => _json(me, 200),
      );
      await auth.restore();
      expect(auth.isOwner, isTrue);
    });

    test('al cerrar sesión se pierde todo permiso', () async {
      final auth = _make(_Store(), (_) => http.Response('', 204));
      await auth.signIn(_saved('mt_auth_session_owner.json'));
      expect(auth.isOwner, isTrue);
      await auth.signOut();
      expect(auth.isOwner, isFalse);
      expect(auth.can(Grants.ordersRead), isFalse);
    });
  });

  group('SecureSessionStore guarda organización y permisos', () {
    test('ida y vuelta conserva grants y organización', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      FlutterSecureStorage.setMockInitialValues({});
      final store = SecureSessionStore();
      await store.save(_saved('mt_auth_session_accountant.json'));
      final back = await store.load();
      expect(back, isNotNull);
      expect(back!.grants, {'suppliers.read', 'orders.read'});
      expect(back.organization?.name, 'Dueña Demo');
      expect(back.token, 'jwt-sintetico-contador');
    });

    test(
      'una sesión guardada antes de multiempresa se lee sin permisos',
      () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        FlutterSecureStorage.setMockInitialValues({
          'auth_session': jsonEncode({
            'token': 'bvs_antiguo',
            'expiresAt': '2099-01-01T00:00:00Z',
            'user': {
              'id': 'u1',
              'email': 'ana@empresa.mx',
              'displayName': 'Ana',
              'role': 'accountant',
            },
          }),
        });
        final back = await SecureSessionStore().load();
        expect(back, isNotNull);
        expect(back!.grants, isEmpty);
        expect(back.organization, isNull);
      },
    );
  });
}
