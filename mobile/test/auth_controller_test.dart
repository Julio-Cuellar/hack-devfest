import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/auth_controller.dart';
import 'package:boveda_proto/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _user = AuthUser(
  id: 'u1',
  email: 'ana@empresa.mx',
  displayName: 'Ana Pérez',
  role: 'accountant',
);

AuthSession _session({
  String token = 'bvs_vigente',
  Duration validFor = const Duration(hours: 5),
}) => AuthSession(
  token: token,
  expiresAt: DateTime.now().add(validFor),
  user: _user,
);

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

final _meBody = {
  'role': 'accountant',
  'permissions': {
    'createOrder': true,
    'rejectOrder': false,
    'requestReview': false,
  },
  'user': {
    'id': 'u1',
    'email': 'ana@empresa.mx',
    'displayName': 'Ana Pérez',
    'role': 'accountant',
  },
};

/// Servidor falso: registra cada petición y responde con [handler].
class _Server {
  _Server(this.handler);

  http.Response Function(http.Request) handler;
  final requests = <http.Request>[];

  List<String> get calls => [
    for (final r in requests) '${r.method} ${r.url.path}',
  ];

  String? authOf(String call) => requests
      .firstWhere((r) => '${r.method} ${r.url.path}' == call)
      .headers['Authorization'];
}

class _SpyStore implements SessionStore {
  _SpyStore([this.saved]);

  AuthSession? saved;
  int clears = 0;
  bool failLoad = false, failSave = false, failClear = false;

  @override
  Future<AuthSession?> load() async {
    if (failLoad) throw StateError('almacén ilegible');
    return saved;
  }

  @override
  Future<void> save(AuthSession s) async {
    if (failSave) throw StateError('no se pudo guardar');
    saved = s;
  }

  @override
  Future<void> clear() async {
    clears++;
    if (failClear) throw StateError('no se pudo borrar');
    saved = null;
  }
}

({AuthController auth, _Server server, _SpyStore store}) _make({
  AuthSession? saved,
  http.Response Function(http.Request)? handler,
}) {
  final server = _Server(handler ?? (_) => _json(_meBody, 200));
  final store = _SpyStore(saved);
  late final AuthController auth;
  auth = AuthController(
    store: store,
    clientFor: (token) => ApiClient(
      baseUrl: 'http://localhost:8080',
      token: token,
      httpClient: MockClient((req) async {
        server.requests.add(req);
        return server.handler(req);
      }),
      onUnauthorized: () => auth.handleUnauthorized(),
    ),
  );
  addTearDown(auth.dispose);
  return (auth: auth, server: server, store: store);
}

http.Response _unauthorized(http.Request _) => _json({
  'error': {
    'code': 'unauthorized',
    'message': 'Falta el token o no es válido.',
  },
}, 401);

void main() {
  group('MemorySessionStore', () {
    test('guarda, lee y borra', () async {
      final store = MemorySessionStore();
      expect(await store.load(), isNull);
      final s = _session();
      await store.save(s);
      expect(await store.load(), same(s));
      await store.clear();
      expect(await store.load(), isNull);
    });

    test('puede arrancar con una sesión', () async {
      final s = _session();
      expect(await MemorySessionStore(s).load(), same(s));
    });
  });

  group('restore', () {
    test('arranca en restoring, sin sesión', () {
      final c = _make();
      expect(c.auth.status, AuthStatus.restoring);
      expect(c.auth.session, isNull);
      expect(c.auth.user, isNull);
    });

    test('sin sesión guardada -> signedOut y no llama al servidor', () async {
      final c = _make();
      await c.auth.restore();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(c.server.calls, isEmpty);
    });

    test(
      'guardada y vencida -> limpia, signedOut y no llama al servidor',
      () async {
        final c = _make(saved: _session(validFor: const Duration(seconds: -1)));
        await c.auth.restore();
        expect(c.auth.status, AuthStatus.signedOut);
        expect(c.store.saved, isNull);
        expect(c.server.calls, isEmpty);
      },
    );

    test(
      'vigente -> valida con me() usando su token y pasa a signedIn',
      () async {
        final c = _make(saved: _session());
        await c.auth.restore();
        expect(c.auth.status, AuthStatus.signedIn);
        expect(c.auth.session!.token, 'bvs_vigente');
        expect(c.auth.user!.email, 'ana@empresa.mx');
        expect(c.server.calls, ['GET /api/me']);
        expect(c.server.authOf('GET /api/me'), 'Bearer bvs_vigente');
        expect(c.auth.profile!.role, 'accountant');
        expect(c.auth.profile!.permissions.createOrder, isTrue);
        expect(c.store.saved, isNotNull);
      },
    );

    test('me() con 401 -> limpia y signedOut', () async {
      final c = _make(saved: _session(), handler: _unauthorized);
      await c.auth.restore();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(c.auth.session, isNull);
      expect(c.store.saved, isNull);
    });

    test('error de red -> conserva la sesión y pasa a signedIn', () async {
      final c = _make(
        saved: _session(),
        handler: (_) => throw const SocketException('sin red'),
      );
      await c.auth.restore();
      expect(c.auth.status, AuthStatus.signedIn);
      expect(c.auth.session, isNotNull);
      expect(c.store.saved, isNotNull);
      expect(c.auth.profile, isNull);
    });

    test('error 500 del servidor tampoco cierra la sesión', () async {
      final c = _make(
        saved: _session(),
        handler: (_) => http.Response('', 500),
      );
      await c.auth.restore();
      expect(c.auth.status, AuthStatus.signedIn);
      expect(c.store.saved, isNotNull);
    });

    test('almacén ilegible -> signedOut', () async {
      final c = _make();
      c.store.failLoad = true;
      await c.auth.restore();
      expect(c.auth.status, AuthStatus.signedOut);
    });

    test(
      'si el usuario entra mientras se restaura, no se pisa su estado',
      () async {
        final c = _make(saved: _session(token: 'bvs_viejo'));
        final pending = c.auth.restore();
        await c.auth.signIn(_session(token: 'bvs_nuevo'));
        await pending;
        expect(c.auth.status, AuthStatus.signedIn);
        expect(c.auth.session!.token, 'bvs_nuevo');
      },
    );

    test('notifica a los oyentes al cambiar de estado', () async {
      final c = _make(saved: _session());
      var n = 0;
      c.auth.addListener(() => n++);
      await c.auth.restore();
      expect(n, greaterThanOrEqualTo(1));
    });
  });

  group('signIn', () {
    test('guarda la sesión, pasa a signedIn y notifica', () async {
      final c = _make();
      var n = 0;
      c.auth.addListener(() => n++);
      final s = _session();
      await c.auth.signIn(s);
      expect(c.auth.status, AuthStatus.signedIn);
      expect(c.auth.session, same(s));
      expect(c.auth.user!.displayName, 'Ana Pérez');
      expect(c.store.saved, same(s));
      expect(n, 1);
    });

    test('si el almacén falla, la sesión sigue en memoria', () async {
      final c = _make();
      c.store.failSave = true;
      await c.auth.signIn(_session());
      expect(c.auth.status, AuthStatus.signedIn);
    });

    test('el cliente de la sesión usa su token', () async {
      final c = _make();
      await c.auth.signIn(_session(token: 'bvs_abc'));
      await c.auth.api!.me();
      expect(c.server.authOf('GET /api/me'), 'Bearer bvs_abc');
      expect(c.auth.api, same(c.auth.api));
    });
  });

  group('signOut', () {
    test('llama a logout con el token, limpia y pasa a signedOut', () async {
      final c = _make(handler: (_) => http.Response('', 204));
      await c.auth.signIn(_session(token: 'bvs_abc'));
      await c.auth.signOut();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(c.auth.session, isNull);
      expect(c.auth.api, isNull);
      expect(c.store.saved, isNull);
      expect(c.server.calls, ['POST /api/auth/logout']);
      expect(c.server.authOf('POST /api/auth/logout'), 'Bearer bvs_abc');
    });

    test('si logout falla por red, igual limpia y no lanza', () async {
      final c = _make(handler: (_) => throw const SocketException('sin red'));
      await c.auth.signIn(_session());
      await c.auth.signOut();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(c.store.saved, isNull);
    });

    test('si logout devuelve 401, igual queda signedOut sin aviso', () async {
      final c = _make(handler: _unauthorized);
      await c.auth.signIn(_session());
      await c.auth.signOut();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(c.auth.notice, isNull);
    });

    test('si el almacén falla al borrar, igual queda signedOut', () async {
      final c = _make(handler: (_) => http.Response('', 204));
      await c.auth.signIn(_session());
      c.store.failClear = true;
      await c.auth.signOut();
      expect(c.auth.status, AuthStatus.signedOut);
    });

    test('estando signedOut no llama al servidor', () async {
      final c = _make();
      await c.auth.restore();
      await c.auth.signOut();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(c.server.calls, isEmpty);
    });

    test('no exige que logout termine para cambiar de estado', () async {
      final c = _make(handler: (_) => http.Response('', 204));
      await c.auth.signIn(_session());
      final states = <AuthStatus>[];
      c.auth.addListener(() => states.add(c.auth.status));
      await c.auth.signOut();
      expect(states.last, AuthStatus.signedOut);
    });
  });

  group('sesión terminada por el servidor (401)', () {
    test(
      'handleUnauthorized limpia, vuelve a signedOut y deja un aviso',
      () async {
        final c = _make();
        await c.auth.signIn(_session());
        c.auth.handleUnauthorized();
        await Future<void>.delayed(Duration.zero);
        expect(c.auth.status, AuthStatus.signedOut);
        expect(c.auth.notice, 'Tu sesión terminó. Inicia sesión de nuevo.');
        expect(c.store.saved, isNull);
      },
    );

    test(
      'un 401 en una petición del cliente de la sesión lo dispara',
      () async {
        final c = _make(handler: _unauthorized);
        await c.auth.signIn(_session());
        await expectLater(c.auth.api!.orders(), throwsA(isA<ApiException>()));
        await Future<void>.delayed(Duration.zero);
        expect(c.auth.status, AuthStatus.signedOut);
        expect(c.auth.notice, contains('Tu sesión terminó'));
      },
    );

    test('dos 401 seguidos notifican una sola vez', () async {
      final c = _make(handler: _unauthorized);
      await c.auth.signIn(_session());
      var n = 0;
      c.auth.addListener(() => n++);
      c.auth.handleUnauthorized();
      c.auth.handleUnauthorized();
      expect(n, 1);
    });

    test('fuera de signedIn se ignora', () async {
      final c = _make();
      c.auth.handleUnauthorized();
      expect(c.auth.status, AuthStatus.restoring);
      expect(c.auth.notice, isNull);
    });

    test('un nuevo inicio de sesión borra el aviso', () async {
      final c = _make();
      await c.auth.signIn(_session());
      c.auth.handleUnauthorized();
      await c.auth.signIn(_session(token: 'bvs_otro'));
      expect(c.auth.notice, isNull);
      expect(c.auth.status, AuthStatus.signedIn);
    });

    test(
      'un login con credenciales malas (sin token) no cierra nada',
      () async {
        final c = _make();
        final client = ApiClient(
          baseUrl: 'http://localhost:8080',
          token: '',
          httpClient: MockClient(
            (_) async =>
                _unauthorized(http.Request('POST', Uri.parse('http://x'))),
          ),
          onUnauthorized: c.auth.handleUnauthorized,
        );
        await expectLater(
          client.login(email: 'a@b.mx', password: 'Clave-segura-2026'),
          throwsA(isA<ApiException>()),
        );
        expect(c.auth.status, AuthStatus.restoring);
        expect(c.auth.notice, isNull);
      },
    );
  });

  group('modo demostración', () {
    test('enterDemo y exitDemo', () async {
      final c = _make();
      await c.auth.restore();
      var n = 0;
      c.auth.addListener(() => n++);
      c.auth.enterDemo();
      expect(c.auth.status, AuthStatus.demo);
      c.auth.exitDemo();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(n, 2);
    });

    test('exitDemo fuera de demo no cambia nada', () async {
      final c = _make();
      await c.auth.signIn(_session());
      c.auth.exitDemo();
      expect(c.auth.status, AuthStatus.signedIn);
    });

    test('enterDemo no puede pisar una sesión iniciada', () async {
      final c = _make();
      await c.auth.signIn(_session());
      c.auth.enterDemo();
      expect(c.auth.status, AuthStatus.signedIn);
    });
  });

  group('dispose', () {
    test('un restore en curso no notifica tras dispose', () async {
      final server = _Server((_) => _json(_meBody, 200));
      final auth = AuthController(
        store: _SpyStore(_session()),
        clientFor: (t) => ApiClient(
          baseUrl: 'http://localhost:8080',
          token: t,
          httpClient: MockClient((req) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return server.handler(req);
          }),
        ),
      );
      final pending = auth.restore();
      auth.dispose();
      await pending; // no debe lanzar "used after being disposed"
    });

    test('signOut en curso no notifica tras dispose', () async {
      final auth = AuthController(
        store: _SpyStore(),
        clientFor: (t) => ApiClient(
          baseUrl: 'http://localhost:8080',
          token: t,
          httpClient: MockClient((req) async {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            return http.Response('', 204);
          }),
        ),
      );
      await auth.signIn(_session());
      final pending = auth.signOut();
      auth.dispose();
      await pending;
    });
  });
}
