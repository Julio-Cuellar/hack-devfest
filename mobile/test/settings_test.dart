import 'dart:convert';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/auth_controller.dart';
import 'package:boveda_proto/main.dart';
import 'package:boveda_proto/screens/settings_screen.dart';
import 'package:boveda_proto/settings_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

// Valores sintéticos de prueba; no son credenciales reales.
const _defaults = AppSettings(
  apiUrl: 'http://build.example:8080',
  ownerToken: 'tok-build-owner',
  accountantToken: 'tok-build-acc',
);
const _ownerTok = 'tok-owner-abc';
const _accTok = 'tok-acc-xyz';

/// Sesión en modo demostración: estas pruebas ejercitan la pantalla de rol.
AuthController _demoAuth() => AuthController(
  store: MemorySessionStore(),
  clientFor: (_) => throw UnimplementedError(),
)..enterDemo();

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _me(String role) => {
  'role': role,
  'permissions': {
    'createOrder': role == 'accountant',
    'rejectOrder': role == 'owner',
    'requestReview': role == 'owner',
  },
};

/// Servidor falso: el token del dueño devuelve owner, el del contador falla
/// con 401 y cualquier otro devuelve accountant.
class _Server {
  final requests = <http.Request>[];

  ApiClient build(String url, String token) => ApiClient(
    baseUrl: url,
    token: token,
    httpClient: MockClient((req) async {
      requests.add(req);
      final auth = req.headers['Authorization'];
      if (auth == 'Bearer $_ownerTok') return _json(_me('owner'), 200);
      if (auth == 'Bearer $_accTok') {
        return _json({
          'error': {'code': 'unauthorized', 'message': 'Token no válido.'},
        }, 401);
      }
      return _json(_me('accountant'), 200);
    }),
  );
}

SettingsController _controller({MemorySettingsStore? store, _Server? server}) {
  final c = SettingsController(
    store: store ?? MemorySettingsStore(defaults: _defaults),
    clientBuilder: (server ?? _Server()).build,
  );
  return c;
}

Future<SettingsController> _loaded({
  MemorySettingsStore? store,
  _Server? server,
}) async {
  final c = _controller(store: store, server: server);
  await c.load();
  return c;
}

Future<void> _pumpSettings(
  WidgetTester tester,
  SettingsController controller,
) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SettingsScope(
        controller: controller,
        child: const SettingsScreen(),
      ),
    ),
  );
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

TextField _textField(WidgetTester tester, String label) =>
    tester.widget<TextField>(
      find.descendant(of: _field(label), matching: find.byType(TextField)),
    );

Iterable<String> _visibleTexts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '');

void main() {
  group('AppSettings y almacén en memoria', () {
    test('sin nada guardado se usan los valores de compilación', () async {
      final store = MemorySettingsStore(defaults: _defaults);
      final s = await store.load();
      expect(s.apiUrl, _defaults.apiUrl);
      expect(s.ownerToken, _defaults.ownerToken);
      expect(s.accountantToken, _defaults.accountantToken);
    });

    test('guardar y volver a cargar conserva los valores', () async {
      final store = MemorySettingsStore(defaults: _defaults);
      await store.save(
        const AppSettings(
          apiUrl: 'https://api.example.org',
          ownerToken: 't1',
          accountantToken: 't2',
        ),
      );
      final s = await store.load();
      expect(s.apiUrl, 'https://api.example.org');
      expect(s.ownerToken, 't1');
      expect(s.accountantToken, 't2');
    });

    test(
      'reset borra lo guardado y vuelve a los valores de compilación',
      () async {
        final store = MemorySettingsStore(defaults: _defaults);
        await store.save(
          const AppSettings(
            apiUrl: 'http://x',
            ownerToken: 'a',
            accountantToken: 'b',
          ),
        );
        await store.reset();
        final s = await store.load();
        expect(s.apiUrl, _defaults.apiUrl);
        expect(s.ownerToken, _defaults.ownerToken);
      },
    );

    test('tokenFor devuelve el token del rol', () {
      expect(_defaults.tokenFor('owner'), 'tok-build-owner');
      expect(_defaults.tokenFor('accountant'), 'tok-build-acc');
    });

    test('los valores de compilación salen de String.fromEnvironment', () {
      // Sin --dart-define en las pruebas, la URL es la de desarrollo.
      expect(AppSettings.buildDefaults.apiUrl, 'http://localhost:8080');
      expect(AppSettings.buildDefaults.ownerToken, isEmpty);
    });

    test('toString no revela los tokens', () {
      expect('$_defaults', isNot(contains('tok-build')));
    });
  });

  group('validación', () {
    test('URL válida', () {
      for (final u in [
        'http://10.0.2.2:8080',
        'https://api.example.org',
        'http://localhost:8080/',
        ' http://192.168.1.5:8080 ',
      ]) {
        expect(validateApiUrl(u), isNull, reason: u);
      }
    });

    test('URL inválida', () {
      for (final u in [
        null,
        '',
        '   ',
        'localhost:8080',
        'ftp://example.org',
        'http://',
        'http://a b',
        'https:///ruta',
      ]) {
        expect(validateApiUrl(u), isNotNull, reason: '$u');
      }
    });

    test('token sin espacios ni saltos de línea', () {
      expect(validateToken(''), isNull); // vacío = sin configurar
      expect(validateToken('abc.DEF-123_x'), isNull);
      expect(validateToken('ab cd'), isNotNull);
      expect(validateToken('ab\ncd'), isNotNull);
    });
  });

  group('SettingsController', () {
    test('carga lo guardado y notifica', () async {
      final store = MemorySettingsStore(defaults: _defaults);
      await store.save(
        const AppSettings(
          apiUrl: 'http://saved',
          ownerToken: 'o',
          accountantToken: 'a',
        ),
      );
      final c = _controller(store: store);
      expect(c.loaded, isFalse);
      var notified = 0;
      c.addListener(() => notified++);
      await c.load();
      expect(c.loaded, isTrue);
      expect(c.settings.apiUrl, 'http://saved');
      expect(notified, greaterThan(0));
    });

    test(
      'clientFor usa la URL y el token vigentes y se reconstruye al guardar',
      () async {
        final server = _Server();
        final c = await _loaded(server: server);
        await c.clientFor('owner').me();
        expect(
          server.requests.last.url.toString(),
          'http://build.example:8080/api/me',
        );
        expect(
          server.requests.last.headers['Authorization'],
          'Bearer tok-build-owner',
        );
        await c.save(
          const AppSettings(
            apiUrl: 'https://nuevo.example',
            ownerToken: 'tok-nuevo',
            accountantToken: '',
          ),
        );
        await c.clientFor('owner').me();
        expect(
          server.requests.last.url.toString(),
          'https://nuevo.example/api/me',
        );
        expect(
          server.requests.last.headers['Authorization'],
          'Bearer tok-nuevo',
        );
      },
    );

    test('tokenMissing refleja los tokens vacíos', () async {
      final c = await _loaded();
      expect(c.tokenMissing('owner'), isFalse);
      await c.save(
        const AppSettings(
          apiUrl: 'http://x',
          ownerToken: '',
          accountantToken: 'a',
        ),
      );
      expect(c.tokenMissing('owner'), isTrue);
      expect(c.tokenMissing('accountant'), isFalse);
    });

    test('reset restablece y notifica', () async {
      final c = await _loaded();
      await c.save(
        const AppSettings(
          apiUrl: 'http://x',
          ownerToken: 'a',
          accountantToken: 'b',
        ),
      );
      var notified = 0;
      c.addListener(() => notified++);
      await c.reset();
      expect(c.settings.apiUrl, _defaults.apiUrl);
      expect(c.settings.ownerToken, _defaults.ownerToken);
      expect(notified, greaterThan(0));
    });
  });

  group('SettingsScreen', () {
    testWidgets('muestra la URL y oculta los tokens por defecto', (
      tester,
    ) async {
      final c = await _loaded();
      await _pumpSettings(tester, c);
      expect(find.text('http://build.example:8080'), findsOneWidget);
      expect(_textField(tester, 'Token del Dueño').obscureText, isTrue);
      expect(_textField(tester, 'Token del Contador').obscureText, isTrue);
      expect(_visibleTexts(tester).where((t) => t.contains('tok-')), isEmpty);
    });

    testWidgets('el botón del ojo muestra y vuelve a ocultar el token', (
      tester,
    ) async {
      final c = await _loaded();
      await _pumpSettings(tester, c);
      await tester.tap(find.byTooltip('Mostrar token del Dueño'));
      await tester.pump();
      expect(_textField(tester, 'Token del Dueño').obscureText, isFalse);
      expect(_textField(tester, 'Token del Contador').obscureText, isTrue);
      await tester.tap(find.byTooltip('Ocultar token del Dueño'));
      await tester.pump();
      expect(_textField(tester, 'Token del Dueño').obscureText, isTrue);
    });

    testWidgets('una URL inválida muestra el error y no guarda', (
      tester,
    ) async {
      final store = MemorySettingsStore(defaults: _defaults);
      final c = await _loaded(store: store);
      await _pumpSettings(tester, c);
      await tester.enterText(_field('URL del servidor'), 'localhost:8080');
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      expect(find.textContaining('http://'), findsWidgets);
      expect(c.settings.apiUrl, _defaults.apiUrl);
      await tester.enterText(_field('URL del servidor'), 'http://a b');
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      expect(c.settings.apiUrl, _defaults.apiUrl);
    });

    testWidgets('Guardar persiste, avisa sin mostrar tokens', (tester) async {
      final store = MemorySettingsStore(defaults: _defaults);
      final c = await _loaded(store: store);
      await _pumpSettings(tester, c);
      await tester.enterText(
        _field('URL del servidor'),
        ' https://nuevo.example ',
      );
      await tester.enterText(_field('Token del Dueño'), 'tok-nuevo-dueno');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      final saved = await store.load();
      expect(saved.apiUrl, 'https://nuevo.example');
      expect(saved.ownerToken, 'tok-nuevo-dueno');
      expect(saved.accountantToken, 'tok-build-acc');
      expect(c.settings.apiUrl, 'https://nuevo.example');
      expect(find.text('Ajustes guardados'), findsOneWidget);
      expect(_visibleTexts(tester).where((t) => t.contains('tok-')), isEmpty);
    });

    testWidgets('Probar conexión muestra el rol o el error de cada token', (
      tester,
    ) async {
      final server = _Server();
      final c = await _loaded(server: server);
      await _pumpSettings(tester, c);
      await tester.enterText(_field('Token del Dueño'), _ownerTok);
      await tester.enterText(_field('Token del Contador'), _accTok);
      await tester.tap(find.text('Probar conexión'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Dueño: el servidor respondió con el rol Dueño'),
        findsOneWidget,
      );
      expect(find.textContaining('Contador: Token no válido.'), findsOneWidget);
      // se probó con los valores escritos, aunque no se hayan guardado
      expect(server.requests.map((r) => r.headers['Authorization']), [
        'Bearer $_ownerTok',
        'Bearer $_accTok',
      ]);
      expect(c.settings.ownerToken, 'tok-build-owner');
      expect(_visibleTexts(tester).where((t) => t.contains('tok-')), isEmpty);
    });

    testWidgets('Probar conexión sin tokens lo avisa y no llama al servidor', (
      tester,
    ) async {
      final server = _Server();
      final c = await _loaded(server: server);
      await _pumpSettings(tester, c);
      await tester.enterText(_field('Token del Dueño'), '');
      await tester.enterText(_field('Token del Contador'), '');
      await tester.tap(find.text('Probar conexión'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No hay tokens configurados'), findsOneWidget);
      expect(server.requests, isEmpty);
    });

    testWidgets('Probar conexión informa los fallos de red sin el token', (
      tester,
    ) async {
      final c = SettingsController(
        store: MemorySettingsStore(defaults: _defaults),
        clientBuilder: (url, token) => ApiClient(
          baseUrl: url,
          token: token,
          httpClient: MockClient(
            (_) async => throw http.ClientException('boom $token'),
          ),
        ),
      );
      await c.load();
      await _pumpSettings(tester, c);
      await tester.tap(find.text('Probar conexión'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No se pudo conectar'), findsWidgets);
      expect(_visibleTexts(tester).where((t) => t.contains('tok-')), isEmpty);
    });

    testWidgets('Restablecer vuelve a los valores de compilación', (
      tester,
    ) async {
      final store = MemorySettingsStore(defaults: _defaults);
      await store.save(
        const AppSettings(
          apiUrl: 'http://otro',
          ownerToken: 'x',
          accountantToken: 'y',
        ),
      );
      final c = await _loaded(store: store);
      await _pumpSettings(tester, c);
      expect(find.text('http://otro'), findsOneWidget);
      await tester.tap(find.text('Restablecer valores de compilación'));
      await tester.pumpAndSettle();
      expect(find.text('http://build.example:8080'), findsOneWidget);
      expect(c.settings.apiUrl, _defaults.apiUrl);
      expect((await store.load()).apiUrl, _defaults.apiUrl);
    });
  });

  group('integración con la app', () {
    testWidgets('el engranaje abre Ajustes y al volver se usan los nuevos', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final server = _Server();
      final c = _controller(server: server);
      await tester.pumpWidget(BovedaApp(settings: c, auth: _demoAuth()));
      await tester.pumpAndSettle();
      expect(find.text('API: http://build.example:8080'), findsOneWidget);

      await tester.tap(find.byTooltip('Ajustes'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
      await tester.enterText(
        _field('URL del servidor'),
        'https://nuevo.example',
      );
      await tester.enterText(_field('Token del Dueño'), _ownerTok);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('API: https://nuevo.example'), findsOneWidget);
      await tester.tap(find.text('Entrar como Dueño'));
      await tester.pumpAndSettle();
      expect(find.text('Rol del servidor: Dueño'), findsOneWidget);
      expect(
        server.requests.last.url.toString(),
        'https://nuevo.example/api/me',
      );
    });

    testWidgets('sin token configurado indica dónde ponerlo', (tester) async {
      final c = _controller(
        store: MemorySettingsStore(
          defaults: const AppSettings(
            apiUrl: 'http://x',
            ownerToken: '',
            accountantToken: '',
          ),
        ),
      );
      await tester.pumpWidget(BovedaApp(settings: c, auth: _demoAuth()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entrar como Dueño'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Falta el token de Dueño'), findsOneWidget);
      expect(find.textContaining('Ajustes'), findsWidgets);
    });

    testWidgets('con un cliente inyectado el engranaje sigue disponible', (
      tester,
    ) async {
      await tester.pumpWidget(
        BovedaApp(clientFor: (_) => throw UnimplementedError()),
      );
      expect(find.byTooltip('Ajustes'), findsOneWidget);
    });
  });
}
