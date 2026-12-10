import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/widgets/account_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

AuthUser _user({String role = 'accountant', String name = 'Ana Pérez'}) =>
    AuthUser(id: 'u1', email: 'ana@empresa.mx', displayName: name, role: role);

Future<void> _pump(
  WidgetTester tester,
  AuthUser user,
  Future<void> Function() onSignOut,
) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        appBar: AppBar(
          title: const Text('Órdenes'),
          actions: [AccountMenu(user: user, onSignOut: onSignOut)],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('el avatar muestra las iniciales y mide al menos 48 dp', (
    tester,
  ) async {
    await _pump(tester, _user(), () async {});
    expect(find.text('AP'), findsOneWidget);
    final size = tester.getSize(find.byType(PopupMenuButton<String>));
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('iniciales con un solo nombre o nombre largo', (tester) async {
    await _pump(tester, _user(name: 'madonna'), () async {});
    expect(find.text('M'), findsOneWidget);
    await _pump(tester, _user(name: 'ana maría de la luz'), () async {});
    expect(find.text('AM'), findsOneWidget);
  });

  testWidgets('el menú muestra nombre, correo, rol en español y la acción', (
    tester,
  ) async {
    await _pump(tester, _user(), () async {});
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('ana@empresa.mx'), findsOneWidget);
    expect(find.text('Contador'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
  });

  testWidgets('el rol owner se muestra como Dueño', (tester) async {
    await _pump(tester, _user(role: 'owner'), () async {});
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Dueño'), findsOneWidget);
  });

  testWidgets('cerrar sesión pide confirmación y cancelar no cierra', (
    tester,
  ) async {
    var calls = 0;
    await _pump(tester, _user(), () async => calls++);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(calls, 0);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(calls, 0);
  });

  testWidgets('confirmar llama onSignOut una vez', (tester) async {
    var calls = 0;
    await _pump(tester, _user(), () async => calls++);
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Cerrar sesión'),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('nombre y correo muy largos no desbordan', (tester) async {
    await _pump(
      tester,
      AuthUser(
        id: 'u',
        email: '${'correo-muy-largo' * 8}@empresa-con-dominio-largo.com.mx',
        displayName: 'Nombre ' * 10,
        role: 'owner',
      ),
      () async {},
    );
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('tiene etiqueta semántica para lectores de pantalla', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _user(), () async {});
    expect(find.byTooltip('Cuenta de Ana Pérez'), findsOneWidget);
    handle.dispose();
  });
}
