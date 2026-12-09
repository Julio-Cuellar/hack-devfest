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
const _invite = 'codigo-de-prueba';

AuthSession _session({String role = 'accountant'}) => AuthSession(
  token: 'bvs_token-de-prueba',
  expiresAt: DateTime.utc(2030, 1, 1),
  user: AuthUser(id: 'u1', email: _email, displayName: 'Ana Pérez', role: role),
);

typedef _Call = ({
  String email,
  String password,
  String displayName,
  String role,
  String? inviteCode,
});

class FakeApi extends Fake implements ApiClient {
  final registerCalls = <_Call>[];
  Future<AuthSession> Function() registerHandler = () async => _session();

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
    required String displayName,
    required String role,
    String? inviteCode,
  }) {
    registerCalls.add((
      email: email,
      password: password,
      displayName: displayName,
      role: role,
      inviteCode: inviteCode,
    ));
    return registerHandler();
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

final _nameField = find.widgetWithText(TextFormField, 'Nombre');
Finder _textsWith(String part) =>
    find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains(part));

final _emailField = find.widgetWithText(TextFormField, 'Correo electrónico');
final _passwordField = find.widgetWithText(TextFormField, 'Contraseña');
final _inviteField = find.widgetWithText(TextFormField, 'Código de invitación');
final _submit = find.widgetWithText(FilledButton, 'Crear cuenta');

Future<void> _pump(
  WidgetTester tester,
  FakeApi api, {
  void Function(AuthSession)? onAuthenticated,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: RegisterScreen(
        api: api,
        onAuthenticated: onAuthenticated ?? (_) {},
      ),
    ),
  );
}

Future<void> _fill(
  WidgetTester tester, {
  String name = '  Ana Pérez ',
  String email = ' Ana@Empresa.mx ',
  String password = _password,
}) async {
  await tester.enterText(_nameField, name);
  await tester.enterText(_emailField, email);
  await tester.enterText(_passwordField, password);
}

Future<void> _tapSubmit(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    _submit,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  // La extensión de una lista perezosa se corrige al llegar al final: se
  // repite para que el botón quede realmente a la vista.
  await tester.ensureVisible(_submit);
  await tester.pump();
  await tester.ensureVisible(_submit);
  await tester.tap(_submit);
  // No se usa pumpAndSettle: tras un registro correcto el indicador de
  // progreso sigue girando hasta que la pantalla se reemplaza.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('por defecto el rol es Contador y no hay código de invitación', (
    tester,
  ) async {
    await _pump(tester, FakeApi());
    expect(_nameField, findsOneWidget);
    expect(_emailField, findsOneWidget);
    expect(_passwordField, findsOneWidget);
    expect(find.text('Contador'), findsOneWidget);
    expect(find.text('Dueño'), findsOneWidget);
    expect(_inviteField, findsNothing);
  });

  testWidgets('el código de invitación aparece solo para Dueño', (
    tester,
  ) async {
    await _pump(tester, FakeApi());
    await tester.tap(find.text('Dueño'));
    await tester.pumpAndSettle();
    expect(_inviteField, findsOneWidget);
    await tester.tap(find.text('Contador'));
    await tester.pumpAndSettle();
    expect(_inviteField, findsNothing);
  });

  testWidgets('las reglas de contraseña cambian en vivo', (tester) async {
    await _pump(tester, FakeApi());
    expect(find.byIcon(Icons.check_circle), findsNothing);
    expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(4));

    await tester.enterText(_passwordField, 'abc');
    await tester.pump();
    // Solo cumple "máximo 72 bytes" y "distinta de tu correo".
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));

    await tester.enterText(_passwordField, 'abcdefghij');
    await tester.pump();
    // Cumple: 10 caracteres, máximo 72 bytes y distinta del correo; falta número.
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
    expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);

    await tester.enterText(_passwordField, _password);
    await tester.pump();
    expect(find.byIcon(Icons.check_circle), findsNWidgets(4));
    expect(find.byIcon(Icons.radio_button_unchecked), findsNothing);

    // Igual al correo: la regla vuelve a pendiente.
    await tester.enterText(_emailField, 'ana12345xy');
    await tester.enterText(_passwordField, 'ANA12345XY');
    await tester.pump();
    expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
  });

  testWidgets('las reglas son accesibles por texto (Cumplida / Pendiente)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, FakeApi());
    expect(
      find.bySemanticsLabel(RegExp(r'^Pendiente: .*10 caracteres')),
      findsOneWidget,
    );
    await tester.enterText(_passwordField, _password);
    await tester.pump();
    expect(
      find.bySemanticsLabel(RegExp(r'^Cumplida: .*10 caracteres')),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('el botón alterna la visibilidad de la contraseña', (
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
  });

  testWidgets('valida localmente sin llamar al servidor', (tester) async {
    final api = FakeApi();
    await _pump(tester, api);
    await _tapSubmit(tester);
    expect(
      find.text('El nombre debe tener entre 2 y 80 caracteres.'),
      findsOneWidget,
    );
    expect(find.text('Escribe un correo válido.'), findsOneWidget);
    expect(
      find.text('La contraseña debe tener al menos 10 caracteres.'),
      findsWidgets,
    );
    expect(api.registerCalls, isEmpty);
  });

  testWidgets('Dueño sin código de invitación no llama al servidor', (
    tester,
  ) async {
    final api = FakeApi();
    await _pump(tester, api);
    await tester.tap(find.text('Dueño'));
    await tester.pumpAndSettle();
    await _fill(tester);
    await _tapSubmit(tester);
    expect(
      find.text('El código de invitación es obligatorio para el rol de dueño.'),
      findsOneWidget,
    );
    expect(api.registerCalls, isEmpty);
  });

  testWidgets('contador: envía datos recortados, sin código, y navega al '
      'inicio una vez', (tester) async {
    final api = FakeApi();
    final received = <AuthSession>[];
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(api: api, onAuthenticated: received.add),
      ),
    );
    await tester.ensureVisible(find.text('Crear cuenta'));
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScreen), findsOneWidget);

    await _fill(tester);
    await _tapSubmit(tester);

    expect(api.registerCalls, hasLength(1));
    final call = api.registerCalls.single;
    expect(
      call.email,
      'Ana@Empresa.mx',
    ); // recortado; el servidor lo pone en minúsculas
    expect(call.displayName, 'Ana Pérez');
    expect(call.password, _password);
    expect(call.role, 'accountant');
    expect(call.inviteCode, isNull);
    expect(received, hasLength(1));
    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('dueño: envía el código de invitación recortado', (tester) async {
    final api = FakeApi();
    await _pump(tester, api);
    await tester.tap(find.text('Dueño'));
    await tester.pumpAndSettle();
    await _fill(tester);
    await tester.enterText(_inviteField, '  $_invite ');
    await _tapSubmit(tester);
    expect(api.registerCalls.single.role, 'owner');
    expect(api.registerCalls.single.inviteCode, _invite);
  });

  testWidgets('doble toque envía una sola petición', (tester) async {
    final api = FakeApi();
    final gate = Completer<AuthSession>();
    api.registerHandler = () => gate.future;
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);
    await _fill(tester);
    await tester.ensureVisible(_submit);
    await tester.tap(_submit);
    await tester.tap(_submit);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    gate.complete(_session());
    await tester.pump();
    await tester.pump();
    expect(api.registerCalls, hasLength(1));
    expect(received, hasLength(1));
  });

  testWidgets('422 con fields: cada mensaje bajo su campo', (tester) async {
    final api = FakeApi()
      ..registerHandler = () async =>
          throw _error(422, 'validation_failed', 'Hay datos inválidos.', {
            'displayName': 'El nombre debe tener entre 2 y 80 caracteres.',
            'email': 'Ya existe una cuenta con ese correo.',
            'password': 'La contraseña debe incluir letras y números.',
            'role': 'Elige un rol válido.',
            'inviteCode':
                'El código de invitación es obligatorio para el rol de dueño.',
          });
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);
    await tester.tap(find.text('Dueño'));
    await tester.pumpAndSettle();
    await _fill(tester);
    await tester.enterText(_inviteField, _invite);
    await _tapSubmit(tester);

    for (final message in [
      'El nombre debe tener entre 2 y 80 caracteres.',
      'Ya existe una cuenta con ese correo.',
      'La contraseña debe incluir letras y números.',
      'Elige un rol válido.',
      'El código de invitación es obligatorio para el rol de dueño.',
    ]) {
      expect(find.text(message), findsOneWidget, reason: message);
    }
    expect(received, isEmpty);
    // Los datos escritos se conservan para corregirlos.
    expect(
      tester
          .widget<EditableText>(
            find.descendant(
              of: _nameField,
              matching: find.byType(EditableText),
            ),
          )
          .controller
          .text,
      '  Ana Pérez ',
    );
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('editar un campo limpia su error del servidor', (tester) async {
    final api = FakeApi()
      ..registerHandler = () async => throw _error(
        422,
        'validation_failed',
        'Hay datos inválidos.',
        {'email': 'Ya existe una cuenta con ese correo.'},
      );
    await _pump(tester, api);
    await _fill(tester);
    await _tapSubmit(tester);
    expect(find.text('Ya existe una cuenta con ese correo.'), findsOneWidget);
    await tester.enterText(_emailField, 'otra@empresa.mx');
    await tester.pump();
    expect(find.text('Ya existe una cuenta con ese correo.'), findsNothing);
  });

  testWidgets('403 muestra el mensaje general en un aviso visible', (
    tester,
  ) async {
    final api = FakeApi()
      ..registerHandler = () async => throw _error(
        403,
        'forbidden',
        'El código de invitación no es válido.',
      );
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);
    await tester.tap(find.text('Dueño'));
    await tester.pumpAndSettle();
    await _fill(tester);
    await tester.enterText(_inviteField, _invite);
    await _tapSubmit(tester);
    expect(find.text('El código de invitación no es válido.'), findsOneWidget);
    expect(_textsWith(_password), findsNothing);
    expect(received, isEmpty);
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('no desborda a 360 dp ni con el teclado abierto', (tester) async {
    final api = FakeApi()
      ..registerHandler = () async => throw _error(
        403,
        'forbidden',
        'El código de invitación no es válido. ' * 4,
      );
    await _pump(tester, api);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(find.text('Dueño'));
    await tester.pumpAndSettle();
    await _fill(tester);
    await tester.enterText(_inviteField, _invite);
    await _tapSubmit(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('autofill, teclado y destinos táctiles de 48 dp', (tester) async {
    await _pump(tester, FakeApi());
    TextField field(Finder f) => tester.widget<TextField>(
      find.descendant(of: f, matching: find.byType(TextField)),
    );
    expect(field(_nameField).autofillHints, contains(AutofillHints.name));
    expect(field(_emailField).autofillHints, contains(AutofillHints.email));
    expect(field(_emailField).keyboardType, TextInputType.emailAddress);
    expect(
      field(_passwordField).autofillHints,
      contains(AutofillHints.newPassword),
    );
    await tester.ensureVisible(_submit);
    expect(tester.getSize(_submit).height, greaterThanOrEqualTo(48));
    expect(
      tester.getSize(find.byType(SegmentedButton<String>)).height,
      greaterThanOrEqualTo(48),
    );
  });
}
