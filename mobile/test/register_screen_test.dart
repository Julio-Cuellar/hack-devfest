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

AuthSession _session({String role = 'accountant'}) => AuthSession(
  token: 'bvs_token-de-prueba',
  expiresAt: DateTime.utc(2030, 1, 1),
  user: AuthUser(id: 'u1', email: _email, displayName: 'Ana Pérez', role: role),
);

typedef _Call = ({
  String email,
  String password,
  String displayName,
  String? role,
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
    String? role,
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
final _createMode = find.text('Crear mi empresa');
final _joinMode = find.text('Unirme con un código');
final _joinSubmit = find.widgetWithText(FilledButton, 'Unirme al equipo');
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

Future<void> _tapSubmit(WidgetTester tester, [Finder? button]) async {
  final submit = button ?? _submit;
  await tester.scrollUntilVisible(
    submit,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  // La extensión de una lista perezosa se corrige al llegar al final: se
  // repite para que el botón quede realmente a la vista.
  await tester.ensureVisible(submit);
  await tester.pump();
  await tester.ensureVisible(submit);
  await tester.tap(submit);
  // No se usa pumpAndSettle: tras un registro correcto el indicador de
  // progreso sigue girando hasta que la pantalla se reemplaza.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('por defecto se crea una empresa: sin rol ni código', (
    tester,
  ) async {
    await _pump(tester, FakeApi());
    expect(_nameField, findsOneWidget);
    expect(_emailField, findsOneWidget);
    expect(_passwordField, findsOneWidget);
    expect(_createMode, findsOneWidget);
    expect(_joinMode, findsOneWidget);
    expect(_inviteField, findsNothing);
    // Se retira el selector Contador / Dueño.
    expect(find.text('Contador'), findsNothing);
    expect(find.text('Dueño'), findsNothing);
    expect(find.text('Rol'), findsNothing);
  });

  testWidgets('«Unirme con un código» muestra el campo y se puede volver', (
    tester,
  ) async {
    await _pump(tester, FakeApi());
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    expect(_inviteField, findsOneWidget);
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(_joinSubmit, 100, scrollable: scrollable);
    expect(_joinSubmit, findsOneWidget);
    await tester.scrollUntilVisible(_createMode, -100, scrollable: scrollable);
    await tester.tap(_createMode);
    await tester.pumpAndSettle();
    expect(_inviteField, findsNothing);
    await tester.scrollUntilVisible(_submit, 100, scrollable: scrollable);
    expect(_submit, findsOneWidget);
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

  testWidgets('crear mi empresa: sin rol ni código en la petición', (
    tester,
  ) async {
    final api = FakeApi();
    await _pump(tester, api);
    await _fill(tester);
    await _tapSubmit(tester);
    expect(api.registerCalls, hasLength(1));
    expect(api.registerCalls.single.role, isNull);
    expect(api.registerCalls.single.inviteCode, isNull);
  });

  testWidgets('unirme: valida el código localmente sin llamar al servidor', (
    tester,
  ) async {
    final api = FakeApi();
    await _pump(tester, api);
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    await _fill(tester);
    await _tapSubmit(tester, _joinSubmit);
    expect(find.text('Escribe tu código de invitación.'), findsOneWidget);
    expect(api.registerCalls, isEmpty);
  });

  testWidgets('unirme: envía el código recortado y el correo invitado', (
    tester,
  ) async {
    final api = FakeApi();
    await _pump(tester, api);
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    await _fill(tester);
    await tester.enterText(_inviteField, '  CODIGO-DE-PRUEBA-0001 ');
    await _tapSubmit(tester, _joinSubmit);
    expect(api.registerCalls, hasLength(1));
    final call = api.registerCalls.single;
    expect(call.inviteCode, 'CODIGO-DE-PRUEBA-0001');
    expect(call.email, 'Ana@Empresa.mx');
    expect(call.role, isNull);
  });

  testWidgets('unirme: el 422 de inviteCode sale bajo su campo', (
    tester,
  ) async {
    final api = FakeApi()
      ..registerHandler = () async => throw _error(
        422,
        'validation_failed',
        'Hay datos inválidos.',
        {'inviteCode': 'El código de invitación no es válido.'},
      );
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    await _fill(tester);
    await tester.enterText(_inviteField, 'CODIGO-DE-PRUEBA-0001');
    await _tapSubmit(tester, _joinSubmit);
    expect(find.text('El código de invitación no es válido.'), findsOneWidget);
    // Solo bajo el campo: no se repite en un aviso general.
    expect(
      find.descendant(
        of: find.byType(AuthErrorBanner),
        matching: find.text('El código de invitación no es válido.'),
      ),
      findsNothing,
    );
    expect(received, isEmpty);
    // Se conserva lo escrito y se limpia el error al editar el código.
    await tester.enterText(_inviteField, 'OTRO');
    await tester.pump();
    expect(find.text('El código de invitación no es válido.'), findsNothing);
  });

  testWidgets('el código no se muestra en ningún aviso ni se envía en modo '
      'crear', (tester) async {
    final api = FakeApi();
    await _pump(tester, api);
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    await tester.enterText(_inviteField, 'CODIGO-DE-PRUEBA-0001');
    await tester.tap(_createMode);
    await tester.pumpAndSettle();
    await _fill(tester);
    await _tapSubmit(tester);
    expect(api.registerCalls.single.inviteCode, isNull);
  });

  testWidgets('el campo del código evita autocorrección y sugerencias', (
    tester,
  ) async {
    await _pump(tester, FakeApi());
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(
      find.descendant(of: _inviteField, matching: find.byType(TextField)),
    );
    expect(field.autocorrect, isFalse);
    expect(field.enableSuggestions, isFalse);
  });

  testWidgets('crear empresa: envía datos recortados y navega al inicio una '
      'vez', (tester) async {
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
    expect(call.role, isNull);
    expect(call.inviteCode, isNull);
    expect(received, hasLength(1));
    expect(find.byType(RegisterScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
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
          });
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);
    await _fill(tester);
    await _tapSubmit(tester);

    for (final message in [
      'El nombre debe tener entre 2 y 80 caracteres.',
      'Ya existe una cuenta con ese correo.',
      'La contraseña debe incluir letras y números.',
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

  testWidgets('un error general del servidor se muestra en un aviso visible', (
    tester,
  ) async {
    final api = FakeApi()
      ..registerHandler = () async =>
          throw _error(503, 'unavailable', 'Servicio no disponible por ahora.');
    final received = <AuthSession>[];
    await _pump(tester, api, onAuthenticated: received.add);
    await _fill(tester);
    await _tapSubmit(tester);
    expect(find.text('Servicio no disponible por ahora.'), findsOneWidget);
    expect(_textsWith(_password), findsNothing);
    expect(received, isEmpty);
    expect(find.byType(RegisterScreen), findsOneWidget);
  });

  testWidgets('no desborda a 360 dp ni con el teclado abierto', (tester) async {
    final api = FakeApi()
      ..registerHandler = () async => throw _error(
        503,
        'unavailable',
        'Servicio no disponible por ahora. ' * 4,
      );
    await _pump(tester, api);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    await _fill(tester);
    await tester.enterText(_inviteField, 'CODIGO-DE-PRUEBA-0001');
    await _tapSubmit(tester, _joinSubmit);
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
    await tester.tap(_joinMode);
    await tester.pumpAndSettle();
    final invite = find.descendant(
      of: _inviteField,
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(invite);
    expect(tester.getSize(invite).height, greaterThanOrEqualTo(48));
  });
}
