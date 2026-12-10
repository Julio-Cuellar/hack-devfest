import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/team_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _code = 'CODIGO-DE-PRUEBA-0001';

Map<String, dynamic> _fx(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync())
        as Map<String, dynamic>;

ApiException _error(int status, String code, String message) =>
    ApiException(statusCode: status, code: code, message: message);

class _Api extends Fake implements ApiClient {
  TeamOverview team0 = TeamOverview.fromJson(_fx('mt_team.json'));
  Object? teamError;
  Completer<void>? gate; // retiene createInvitation
  final calls = <String>[];
  int teamCalls = 0;
  Object? actionError;

  @override
  Future<TeamOverview> team() async {
    teamCalls++;
    final e = teamError;
    if (e != null) throw e;
    return team0;
  }

  @override
  Future<TeamInvitation> createInvitation(
    String email,
    Iterable<String> permissions,
  ) async {
    calls.add('invite|$email|${permissions.join(',')}');
    if (gate != null) await gate!.future;
    final e = actionError;
    if (e != null) throw e;
    return TeamInvitation.fromJson(_fx('mt_invitation_created.json'));
  }

  @override
  Future<TeamMember> updateMemberPermissions(
    String id,
    Iterable<String> permissions,
  ) async {
    calls.add('update|$id|${permissions.join(',')}');
    final e = actionError;
    if (e != null) throw e;
    return TeamMember.fromJson(_fx('mt_member.json'));
  }

  @override
  Future<void> removeMember(String id) async {
    calls.add('remove|$id');
    final e = actionError;
    if (e != null) throw e;
  }

  @override
  Future<void> revokeInvitation(String id) async {
    calls.add('revoke|$id');
    final e = actionError;
    if (e != null) throw e;
  }
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _open(WidgetTester tester, _Api api) async {
  _phone(tester);
  await tester.pumpWidget(MaterialApp(home: TeamScreen(api: api)));
  await tester.pumpAndSettle();
}

Finder _inDialog(Finder f) =>
    find.descendant(of: find.byType(AlertDialog), matching: f);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _openInvite(WidgetTester tester) async {
  await tester.tap(find.text('Invitar'));
  await tester.pumpAndSettle();
}

Finder _check(String grant) =>
    find.widgetWithText(CheckboxListTile, Grants.label(grant));

/// La lista construye sus filas al desplazarse: se baja hasta la fila antes
/// de tocarla.
Future<void> _bringIntoView(WidgetTester tester, Finder f) async {
  // Un campo con foco vuelve a mostrar su cursor y deshace el desplazamiento.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  await tester.scrollUntilVisible(
    f,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder f) async {
  await _bringIntoView(tester, f);
  await tester.tap(f);
}

void main() {
  group('lista', () {
    testWidgets('miembros e invitaciones con su estado', (tester) async {
      await _open(tester, _Api());
      expect(find.text('Equipo'), findsWidgets);
      expect(find.text('Dueña Demo'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(find.text('ana@empresa.mx'), findsOneWidget);
      expect(find.text('Dueño'), findsOneWidget);
      expect(find.text('Contador'), findsOneWidget);
      expect(find.text('Todos los permisos'), findsOneWidget);
      expect(find.text(Grants.label(Grants.suppliersRead)), findsOneWidget);
      // También la lleva la invitación pendiente de Luis.
      expect(find.text(Grants.label(Grants.ordersRead)), findsNWidgets(2));
      expect(find.text('luis@empresa.mx'), findsOneWidget);
      expect(find.text('Pendiente'), findsOneWidget);
      expect(find.text('Vencida'), findsOneWidget);
    });

    testWidgets('nunca muestra códigos de invitación', (tester) async {
      await _open(tester, _Api());
      expect(find.textContaining('CODIGO'), findsNothing);
    });

    testWidgets('estado de carga', (tester) async {
      _phone(tester);
      final api = _Api();
      await tester.pumpWidget(MaterialApp(home: TeamScreen(api: api)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('error con reintento', (tester) async {
      final api = _Api()
        ..teamError = _error(0, 'network_error', 'No se pudo conectar.');
      await _open(tester, api);
      expect(find.text('No se pudo conectar.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Invitar'), findsNothing);
      api.teamError = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(api.teamCalls, 2);
    });

    testWidgets('sin invitaciones: estado vacío claro', (tester) async {
      final api = _Api()
        ..team0 = TeamOverview(
          members: TeamOverview.fromJson(_fx('mt_team.json')).members,
          invitations: const [],
        );
      await _open(tester, api);
      expect(find.text('No hay invitaciones.'), findsOneWidget);
    });

    testWidgets('un miembro deshabilitado no ofrece acciones', (tester) async {
      final json = _fx('mt_team.json');
      (json['members'] as List)[1]['active'] = false;
      final api = _Api()..team0 = TeamOverview.fromJson(json);
      await _open(tester, api);
      expect(find.text('Deshabilitado'), findsOneWidget);
      expect(find.byTooltip('Quitar a Ana Pérez'), findsNothing);
      expect(find.byTooltip('Editar permisos de Ana Pérez'), findsNothing);
    });

    testWidgets('el dueño no tiene editar ni quitar', (tester) async {
      await _open(tester, _Api());
      expect(find.byTooltip('Editar permisos de Dueña Demo'), findsNothing);
      expect(find.byTooltip('Quitar a Dueña Demo'), findsNothing);
      expect(find.byTooltip('Editar permisos de Ana Pérez'), findsOneWidget);
    });

    testWidgets('no desborda a 360 dp con nombres y correos largos', (
      tester,
    ) async {
      final json = _fx('mt_team.json');
      final m = (json['members'] as List)[1] as Map;
      m['displayName'] = 'Nombre Muy Largo ' * 6;
      m['email'] = '${'correo-muy-largo' * 5}@empresa.mx';
      m['permissions'] = Grants.all;
      (json['invitations'] as List)[0]['email'] =
          '${'invitada-larga' * 5}@empresa.mx';
      final api = _Api()..team0 = TeamOverview.fromJson(json);
      await _open(tester, api);
      expect(tester.takeException(), isNull);
    });

    testWidgets('áreas táctiles de 48 dp y etiquetas para lectores', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, _Api());
      for (final tip in [
        'Editar permisos de Ana Pérez',
        'Quitar a Ana Pérez',
        'Revocar invitación de luis@empresa.mx',
      ]) {
        final f = find.byTooltip(tip);
        expect(f, findsOneWidget, reason: tip);
        await tester.ensureVisible(f);
        final size = tester.getSize(f);
        expect(size.width, greaterThanOrEqualTo(48), reason: tip);
        expect(size.height, greaterThanOrEqualTo(48), reason: tip);
        final data = tester.getSemantics(f).getSemanticsData();
        expect('${data.label} ${data.tooltip}', contains(tip), reason: tip);
      }
      expect(
        tester
            .getSize(find.widgetWithText(FloatingActionButton, 'Invitar'))
            .height,
        greaterThanOrEqualTo(48),
      );
      handle.dispose();
    });
  });

  group('invitar', () {
    testWidgets('el formulario ofrece los seis permisos con descripción', (
      tester,
    ) async {
      await _open(tester, _Api());
      await _openInvite(tester);
      expect(find.byType(CheckboxListTile), findsNWidgets(6));
      for (final g in Grants.all) {
        await _bringIntoView(tester, _check(g));
        expect(_check(g), findsOneWidget, reason: g);
        expect(find.text(Grants.description(g)), findsOneWidget, reason: g);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('correo inválido: error local y ninguna petición', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api);
      await _openInvite(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'no-es-correo',
      );
      await _tapVisible(tester, find.text('Crear invitación'));
      await tester.pump();
      expect(find.text('Escribe un correo válido.'), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('crea la invitación con los permisos marcados y muestra el '
        'código una sola vez', (tester) async {
      final api = _Api();
      await _open(tester, api);
      await _openInvite(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        '  nuevo@empresa.mx ',
      );
      await _tapVisible(tester, _check(Grants.ordersRead));
      await _tapVisible(tester, _check(Grants.suppliersRead));
      await _tapVisible(tester, find.text('Crear invitación'));
      await _settle(tester);

      expect(api.calls, ['invite|nuevo@empresa.mx|suppliers.read,orders.read']);
      // Diálogo con el código, el aviso y las dos acciones.
      expect(_inDialog(find.text(_code)), findsOneWidget);
      expect(
        _inDialog(find.textContaining('no se vuelve a mostrar')),
        findsOneWidget,
      );
      expect(_inDialog(find.text('Copiar código')), findsOneWidget);
      expect(_inDialog(find.text('Listo')), findsOneWidget);

      await tester.tap(_inDialog(find.text('Listo')));
      await tester.pumpAndSettle();
      // El código desaparece y la lista se refresca.
      expect(find.text(_code), findsNothing);
      expect(find.textContaining('CODIGO'), findsNothing);
      expect(find.byType(TeamScreen), findsOneWidget);
      expect(api.teamCalls, 2);
    });

    testWidgets('«Copiar código» deja el código en el portapapeles', (
      tester,
    ) async {
      final copied = <String?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String?);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final api = _Api();
      await _open(tester, api);
      await _openInvite(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'nuevo@empresa.mx',
      );
      await _tapVisible(tester, find.text('Crear invitación'));
      await _settle(tester);
      await tester.tap(_inDialog(find.text('Copiar código')));
      await tester.pump();
      expect(copied, [_code]);
      expect(find.text('Código copiado'), findsOneWidget);
    });

    testWidgets('el diálogo del código no se cierra tocando fuera', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api);
      await _openInvite(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'nuevo@empresa.mx',
      );
      await _tapVisible(tester, find.text('Crear invitación'));
      await _settle(tester);
      await tester.tapAt(const Offset(4, 4));
      await tester.pumpAndSettle();
      expect(_inDialog(find.text(_code)), findsOneWidget);
    });

    testWidgets('doble toque: una sola invitación', (tester) async {
      final api = _Api()..gate = Completer<void>();
      await _open(tester, api);
      await _openInvite(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'nuevo@empresa.mx',
      );
      final submit = find.text('Crear invitación');
      await _bringIntoView(tester, submit);
      await tester.tap(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(api.calls, hasLength(1));
      api.gate!.complete();
      await _settle(tester);
      expect(api.calls, hasLength(1));
    });

    testWidgets('422: cada mensaje bajo su campo y se puede reintentar', (
      tester,
    ) async {
      final api = _Api()
        ..actionError = const ApiException(
          statusCode: 422,
          code: 'validation_failed',
          message: 'Hay datos inválidos.',
          fields: {
            'email': 'Ya existe una invitación pendiente.',
            'permissions': 'Permiso desconocido.',
          },
        );
      await _open(tester, api);
      await _openInvite(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'nuevo@empresa.mx',
      );
      await _tapVisible(tester, find.text('Crear invitación'));
      await _settle(tester);
      expect(find.text('Ya existe una invitación pendiente.'), findsOneWidget);
      expect(find.text('Permiso desconocido.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
      // Sigue en el formulario con lo escrito.
      expect(find.text('nuevo@empresa.mx'), findsOneWidget);
    });

    testWidgets('403 se muestra como aviso visible', (tester) async {
      final api = _Api()
        ..actionError = _error(
          403,
          'forbidden',
          'No tienes permiso para esta acción.',
        );
      await _open(tester, api);
      await _openInvite(tester);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'nuevo@empresa.mx',
      );
      await _tapVisible(tester, find.text('Crear invitación'));
      await _settle(tester);
      expect(find.text('No tienes permiso para esta acción.'), findsOneWidget);
    });

    testWidgets('el formulario no desborda con teclado abierto a 360 dp', (
      tester,
    ) async {
      await _open(tester, _Api());
      await _openInvite(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('editar permisos', () {
    testWidgets('el diálogo parte de los permisos actuales y guarda', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api);
      await tester.tap(find.byTooltip('Editar permisos de Ana Pérez'));
      await tester.pumpAndSettle();
      expect(_inDialog(find.text('Permisos de Ana Pérez')), findsOneWidget);
      bool checked(String g) => tester
          .widget<CheckboxListTile>(
            find.descendant(of: find.byType(AlertDialog), matching: _check(g)),
          )
          .value!;
      expect(checked(Grants.suppliersRead), isTrue);
      expect(checked(Grants.ordersRead), isTrue);
      expect(checked(Grants.ordersCreate), isFalse);

      final create = find.descendant(
        of: find.byType(AlertDialog),
        matching: _check(Grants.ordersCreate),
      );
      await tester.ensureVisible(create);
      await tester.tap(create);
      await tester.pump();
      final sup = find.descendant(
        of: find.byType(AlertDialog),
        matching: _check(Grants.suppliersRead),
      );
      await tester.ensureVisible(sup);
      await tester.tap(sup);
      await tester.pump();
      await tester.tap(_inDialog(find.text('Guardar')));
      await _settle(tester);

      expect(api.calls, ['update|u-acct|orders.read,orders.create']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(api.teamCalls, 2);
    });

    testWidgets('cancelar no llama al servidor', (tester) async {
      final api = _Api();
      await _open(tester, api);
      await tester.tap(find.byTooltip('Editar permisos de Ana Pérez'));
      await tester.pumpAndSettle();
      await tester.tap(_inDialog(find.text('Cancelar')));
      await tester.pumpAndSettle();
      expect(api.calls, isEmpty);
    });

    testWidgets('un error del servidor se muestra y no se pierde la lista', (
      tester,
    ) async {
      final api = _Api()
        ..actionError = _error(404, 'not_found', 'No encontrado.');
      await _open(tester, api);
      await tester.tap(find.byTooltip('Editar permisos de Ana Pérez'));
      await tester.pumpAndSettle();
      await tester.tap(_inDialog(find.text('Guardar')));
      await _settle(tester);
      expect(find.text('No encontrado.'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsOneWidget);
    });

    testWidgets('el diálogo no desborda a 360 dp', (tester) async {
      await _open(tester, _Api());
      await tester.tap(find.byTooltip('Editar permisos de Ana Pérez'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('quitar miembro', () {
    testWidgets('pide confirmación y cancelar no hace nada', (tester) async {
      final api = _Api();
      await _open(tester, api);
      await tester.tap(find.byTooltip('Quitar a Ana Pérez'));
      await tester.pumpAndSettle();
      expect(_inDialog(find.textContaining('Ana Pérez')), findsWidgets);
      expect(
        _inDialog(find.textContaining('cerrarán sus sesiones')),
        findsOneWidget,
      );
      await tester.tap(_inDialog(find.text('Cancelar')));
      await tester.pumpAndSettle();
      expect(api.calls, isEmpty);
    });

    testWidgets('confirmar quita al miembro y refresca', (tester) async {
      final api = _Api();
      await _open(tester, api);
      await tester.tap(find.byTooltip('Quitar a Ana Pérez'));
      await tester.pumpAndSettle();
      await tester.tap(_inDialog(find.text('Quitar')));
      await _settle(tester);
      expect(api.calls, ['remove|u-acct']);
      expect(api.teamCalls, 2);
      expect(find.text('Miembro quitado'), findsOneWidget);
    });

    testWidgets('un 409 se muestra con el mensaje del servidor', (
      tester,
    ) async {
      final api = _Api()
        ..actionError = _error(
          409,
          'invalid_state',
          'No se puede quitar al dueño.',
        );
      await _open(tester, api);
      await tester.tap(find.byTooltip('Quitar a Ana Pérez'));
      await tester.pumpAndSettle();
      await tester.tap(_inDialog(find.text('Quitar')));
      await _settle(tester);
      expect(find.text('No se puede quitar al dueño.'), findsOneWidget);
    });
  });

  group('revocar invitación', () {
    testWidgets('solo las pendientes tienen revocar', (tester) async {
      await _open(tester, _Api());
      expect(
        find.byTooltip('Revocar invitación de luis@empresa.mx'),
        findsOneWidget,
      );
      expect(
        find.byTooltip('Revocar invitación de vieja@empresa.mx'),
        findsNothing,
      );
    });

    testWidgets('revoca y refresca', (tester) async {
      final api = _Api();
      await _open(tester, api);
      await tester.tap(find.byTooltip('Revocar invitación de luis@empresa.mx'));
      await _settle(tester);
      expect(api.calls, ['revoke|inv-1']);
      expect(api.teamCalls, 2);
      expect(find.text('Invitación revocada'), findsOneWidget);
    });

    testWidgets('un error al revocar se muestra', (tester) async {
      final api = _Api()
        ..actionError = _error(404, 'not_found', 'No encontrado.');
      await _open(tester, api);
      await tester.tap(find.byTooltip('Revocar invitación de luis@empresa.mx'));
      await _settle(tester);
      expect(find.text('No encontrado.'), findsOneWidget);
    });
  });
}
