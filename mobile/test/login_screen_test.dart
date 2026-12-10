import 'dart:async';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/login_screen.dart';
import 'package:boveda_proto/screens/register_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Valores sintéticos: no son credenciales reales.
const _email = 'ana@empresa.mx';
const _password = 'Clave-segura-2026';

AuthSession _session() => AuthSession(
  token: 'bvs_token-de-prueba',
  expiresAt: DateTime.utc(2030, 1, 1),
  user: const AuthUser(
    id: 'u1',
    email: _email,
    displayName: 'Ana Pérez',
    role: 'accountant',
  ),
);

class FakeApi extends Fake implements ApiClient {
  final loginCalls = <({String email, String password})>[];
  Future<AuthSession> Function() loginHandler = () async => _session();

  @override
  Future<AuthSession> login({required String email, required String password}) {
    loginCalls.add((email: email, password: password));
    return loginHandler();
  }
}

ApiException _error(
  int status,
  String code,
  String message, [
  Map<String, String> fields = const {},
]) => ApiException(
  statusCode: status,
  code: code,
  message: message,
  fields: fields,
);

Finder _textsWith(String part) =>
    find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains(part));

final _emailField = find.widgetWithText(TextFormField, 'Correo electrónico');
final _passwordField = find.widgetWithText(TextFormField, 'Contraseña');

String _text(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .controller
    .text;

Future<void> _pump(
  WidgetTester tester,
  FakeApi api, {
  void Function(AuthSession)? onAuthenticated,
  VoidCallback? onDemo,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: LoginScreen(
        api: api,
        onAuthenticated: onAuthenticated ?? (_) {},
        onDemo: onDemo,
      ),
    ),
  );
}

Future<void> _fillAndSubmit(WidgetTester tester) async {
  await tester.enterText(_emailField, _email);
  await tester.enterText(_passwordField, _password);
  final button = find.widgetWithText(FilledButton, 'Entrar');
  await tester.scrollUntilVisible(
    button,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  // La extensión de una lista perezosa se corrige al llegar al final: se
  // repite para que el botón quede realmente a la vista.
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra los campos y oculta el modo demostración sin onDemo', (
    tester,
  ) async {
    await _pump(tester, FakeApi());
    expect(_emailField, findsOneWidget);
    expect(_passwordField, findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Entrar'), findsOneWidget);
    expect(find.text('Crear cuenta'), findsOneWidget);
    expect(find.text('Entrar en modo demostración'), findsNothing);
  });

  testWidgets('con onDemo muestra el botón y lo invoca', (tester) async {
    var demo = 0;
    await _pump(tester, FakeApi(), onDemo: () => demo++);
    await tester.ensureVisible(find.text('Entrar en modo demostración'));
    await tester.tap(find.text('Entrar en modo demostración'));
    await tester.pump();
    expect(demo, 1);
  });

  testWidgets('la contraseña va oculta y el botón alterna su visibilidad', (
    tester,
  ) async {
    await _pump(tester, FakeApi());
    bool obscured() => tester
        .widget<EditableText>(
          find.descendant(
            of: _passwordField,
            matching: find.byType(EditableText),
          ),
        )
        .obscureText;
    expect(obscured(), isTrue);
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pump();
    expect(obscured(), isFalse);
    await tester.tap(find.byTooltip('Ocultar contraseña'));
    await tester.pump();
    expect(obscured(), isTrue);
  });

  testWidgets('valida localmente sin llamar al servidor', (tester) async {
    final api = FakeApi();
    await _pump(tester, api);
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(find.text('Escribe tu contraseña.'), findsOneWidget);
    expect(api.loginCalls, isEmpty);

    // Correo con mala forma.
    await tester.enterText(_emailField, 'ana@');
    await tester.enterText(_passwordField, _password);
    await tester.tap(find.widgetWithText(FilledButton, 'Entrar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(api.loginCalls, isEmpty);
  });

  testWidgets('éxito: recorta el correo y llama onAuthenticated una vez aunque '
      'se toque dos veces', (tester) async {
    final api = FakeApi();
    final gate = Completer<AuthSession>();
    api.loginHandler = () => gate.future;
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);

    await tester.enterText(_emailField, '  $_email ');
    await tester.enterText(_passwordField, _password);
    final button = find.widgetWithText(FilledButton, 'Entrar');
    await tester.tap(button);
    await tester.tap(button); // segundo toque antes de reconstruir
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete(_session());
    await tester.pump();
    await tester.pump();

    expect(api.loginCalls, hasLength(1));
    expect(api.loginCalls.single.email, _email);
    expect(api.loginCalls.single.password, _password);
    expect(received, hasLength(1));
    expect(received.single.token, 'bvs_token-de-prueba');
  });

  testWidgets('401 muestra el mensaje tal cual, limpia la contraseña y '
      'conserva el correo', (tester) async {
    final api = FakeApi()
      ..loginHandler = () async =>
          throw _error(401, 'unauthorized', 'Correo o contraseña incorrectos.');
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);
    await _fillAndSubmit(tester);

    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(_text(tester, _passwordField), isEmpty);
    expect(_text(tester, _emailField), _email);
    expect(received, isEmpty);
    // La contraseña no aparece en ninguna parte de la pantalla.
    expect(_textsWith(_password), findsNothing);
    // Se puede reintentar (el guardián se libera).
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton).first).onPressed,
      isNotNull,
    );
  });

  testWidgets('429 muestra el aviso y conserva la contraseña escrita', (
    tester,
  ) async {
    final api = FakeApi()
      ..loginHandler = () async => throw _error(
        429,
        'too_many_attempts',
        'Demasiados intentos. Intenta de nuevo en unos minutos.',
      );
    await _pump(tester, api);
    await _fillAndSubmit(tester);

    expect(
      find.text('Demasiados intentos. Intenta de nuevo en unos minutos.'),
      findsOneWidget,
    );
    expect(_text(tester, _emailField), _email);
    expect(_text(tester, _passwordField), _password);
  });

  testWidgets('422 con fields los muestra bajo cada campo', (tester) async {
    final api = FakeApi()
      ..loginHandler = () async =>
          throw _error(422, 'validation_failed', 'Hay datos inválidos.', {
            'email': 'Escribe un correo válido.',
            'password': 'La contraseña debe tener al menos 10 caracteres.',
          });
    await _pump(tester, api);
    await _fillAndSubmit(tester);

    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(
      find.text('La contraseña debe tener al menos 10 caracteres.'),
      findsOneWidget,
    );
    expect(find.text('Hay datos inválidos.'), findsNothing);
  });

  testWidgets('un error inesperado muestra un aviso genérico sin datos', (
    tester,
  ) async {
    final api = FakeApi()
      ..loginHandler = () async => throw StateError('detalle interno');
    await _pump(tester, api);
    await _fillAndSubmit(tester);

    expect(
      find.text('No se pudo completar la operación. Intenta de nuevo.'),
      findsOneWidget,
    );
    expect(_textsWith('detalle interno'), findsNothing);
    expect(_textsWith(_password), findsNothing);
  });

  testWidgets('un error de red conserva su mensaje', (tester) async {
    final api = FakeApi()
      ..loginHandler = () async => throw _error(
        0,
        'network_error',
        'No se pudo conectar con el servidor.',
      );
    await _pump(tester, api);
    await _fillAndSubmit(tester);
    expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);
  });

  testWidgets('"Crear cuenta" abre RegisterScreen', (tester) async {
    await _pump(tester, FakeApi());
    await tester.ensureVisible(find.text('Crear cuenta'));
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('no desborda a 360 dp ni con el teclado abierto', (tester) async {
    await _pump(tester, FakeApi(), onDemo: () {});
    expect(tester.takeException(), isNull);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Error largo del servidor con el teclado abierto.
    final api = FakeApi()
      ..loginHandler = () async => throw _error(
        429,
        'too_many_attempts',
        'Demasiados intentos. Intenta de nuevo en unos minutos. ' * 3,
      );
    await _pump(tester, api, onDemo: () {});
    await _fillAndSubmit(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('los botones miden al menos 48 dp y tienen autofill', (
    tester,
  ) async {
    await _pump(tester, FakeApi(), onDemo: () {});
    for (final label in [
      'Entrar',
      'Crear cuenta',
      'Entrar en modo demostración',
    ]) {
      final button = find.ancestor(
        of: find.text(label),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(
        tester.getSize(button).height,
        greaterThanOrEqualTo(48),
        reason: label,
      );
    }
    TextField field(Finder f) => tester.widget<TextField>(
      find.descendant(of: f, matching: find.byType(TextField)),
    );
    expect(field(_emailField).autofillHints, contains(AutofillHints.email));
    expect(field(_emailField).keyboardType, TextInputType.emailAddress);
    expect(
      field(_passwordField).autofillHints,
      contains(AutofillHints.password),
    );
  });
}
