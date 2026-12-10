import 'dart:async';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/new_supplier_screen.dart';
import 'package:boveda_proto/screens/supplier_detail_screen.dart';
import 'package:boveda_proto/screens/suppliers_screen.dart';
import 'package:boveda_proto/widgets/destination_diff.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime.utc(2026, 12, 9, 22, 40);
const _registered = '0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d359';
const _proposed = '0xAAAA16095ca1df60bB79Ce92cE3Ea74c37c5d359';
const _net = 'EVM · red de prueba (por confirmar)';
const _asset = 'USDC (prueba)';

final _owner = Session(
  role: 'owner',
  permissions: const Permissions(
    createOrder: false,
    rejectOrder: true,
    requestReview: true,
  ),
  grants: Grants.all.toSet(),
);
final _accountant = Session(
  role: 'accountant',
  permissions: const Permissions(
    createOrder: true,
    rejectOrder: false,
    requestReview: false,
  ),
  grants: Grants.all.toSet(),
);

Session _accountantWith(Set<String> grants) => Session(
  role: 'accountant',
  permissions: const Permissions(
    createOrder: true,
    rejectOrder: false,
    requestReview: false,
  ),
  grants: grants,
);

DestinationChange _change({
  String id = 'c1',
  String status = 'pending',
  String? decisionReason,
}) => DestinationChange(
  id: id,
  previousDestination: _registered,
  newDestination: _proposed,
  reason: 'Cambio de banco',
  status: status,
  decisionReason: decisionReason,
  createdAt: _t,
  decidedAt: status == 'pending' ? null : _t,
);

Supplier _supplier({
  String id = 's1',
  String name = 'Proveedor Demo',
  String status = 'verified',
  DestinationChange? pending,
}) => Supplier(
  id: id,
  name: name,
  network: _net,
  asset: _asset,
  registeredDestination: _registered,
  status: status,
  createdAt: _t,
  pendingChange: pending,
);

SupplierDetail _detail({
  String status = 'verified',
  bool pending = false,
  List<SupplierEvent>? events,
  List<DestinationChange>? changes,
}) {
  final change = pending ? _change() : null;
  return SupplierDetail(
    supplier: _supplier(status: status, pending: change),
    events:
        events ??
        [SupplierEvent(id: 'e1', type: 'supplier_created', createdAt: _t)],
    destinationChanges: changes ?? [?change],
  );
}

ApiException _api(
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

class _Api extends Fake implements ApiClient {
  List<Supplier> list = [];
  Object? listError;
  int listCalls = 0;

  SupplierDetail detail = _detail();
  int detailCalls = 0;
  Object? detailError;

  Completer<void>? gate;
  final calls = <String>[];
  Object? actionError; // se lanza en la siguiente acción
  int blocked = 0;

  Future<void> _enter(String call) async {
    calls.add(call);
    if (gate != null) await gate!.future;
    final e = actionError;
    if (e != null) throw e;
  }

  @override
  Future<List<Supplier>> suppliers() async {
    listCalls++;
    if (listError != null) throw listError!;
    return list;
  }

  @override
  Future<SupplierDetail> supplier(String id) async {
    detailCalls++;
    if (detailError != null) throw detailError!;
    return detail;
  }

  @override
  Future<SupplierDetail> createSupplier({
    required String name,
    required String network,
    required String asset,
    required String registeredDestination,
  }) async {
    await _enter('create|$name|$network|$asset|$registeredDestination');
    return _detail(status: 'pending_verification');
  }

  @override
  Future<SupplierDetail> verifySupplier(String id) async {
    await _enter('verify|$id');
    detail = _detail();
    return detail;
  }

  @override
  Future<SupplierDetail> rejectSupplier(String id, String reason) async {
    await _enter('reject|$id|$reason');
    detail = _detail(status: 'rejected');
    return detail;
  }

  @override
  Future<SupplierDetail> requestDestinationChange(
    String id, {
    required String newDestination,
    required String reason,
  }) async {
    await _enter('request|$id|$newDestination|$reason');
    detail = _detail(pending: true);
    return detail;
  }

  @override
  Future<ChangeDecision> approveDestinationChange(
    String id,
    String changeId,
  ) async {
    await _enter('approve|$id|$changeId');
    detail = _detail();
    return ChangeDecision(supplier: detail, blockedOrders: blocked);
  }

  @override
  Future<ChangeDecision> rejectDestinationChange(
    String id,
    String changeId,
    String reason,
  ) async {
    await _enter('rejectChange|$id|$changeId|$reason');
    detail = _detail();
    return ChangeDecision(supplier: detail, blockedOrders: 0);
  }
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _inDialog(Finder f) =>
    find.descendant(of: find.byType(AlertDialog), matching: f);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  group('lista de proveedores', () {
    Future<void> pumpList(WidgetTester tester, _Api api, Session s) async {
      _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: SuppliersScreen(key: UniqueKey(), api: api, session: s),
        ),
      );
      await tester.pumpAndSettle();
    }

    final three = [
      _supplier(id: 'a', name: 'Alfa'),
      _supplier(id: 'b', name: 'Beta', status: 'pending_verification'),
      _supplier(id: 'c', name: 'Gamma', status: 'rejected'),
    ];

    testWidgets('tarjetas con nombre, red, activo y chip de estado', (
      tester,
    ) async {
      final api = _Api()..list = three;
      await pumpList(tester, api, _owner);
      expect(find.text('Alfa'), findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
      expect(find.text('Gamma'), findsOneWidget);
      expect(find.text('Verificado'), findsOneWidget);
      expect(find.text('Pendiente de verificación'), findsOneWidget);
      expect(find.text('Rechazado'), findsOneWidget);
      expect(find.textContaining(_net), findsWidgets);
      expect(find.textContaining(_asset), findsWidgets);
      expect(find.text('Cambio de cuenta pendiente'), findsNothing);
    });

    testWidgets('insignia de cambio de cuenta pendiente', (tester) async {
      final api = _Api()
        ..list = [
          _supplier(id: 'a', name: 'Alfa', pending: _change()),
          _supplier(id: 'b', name: 'Beta'),
        ];
      await pumpList(tester, api, _owner);
      expect(find.text('Cambio de cuenta pendiente'), findsOneWidget);
    });

    testWidgets('estado vacío', (tester) async {
      await pumpList(tester, _Api(), _owner);
      expect(find.text('Todavía no hay proveedores.'), findsOneWidget);
    });

    testWidgets('error con Reintentar que vuelve a cargar', (tester) async {
      final api = _Api()
        ..listError = _api(0, 'network_error', 'No se pudo conectar.');
      await pumpList(tester, api, _owner);
      expect(find.text('No se pudo conectar.'), findsOneWidget);
      api
        ..listError = null
        ..list = three;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Alfa'), findsOneWidget);
      expect(find.text('No se pudo conectar.'), findsNothing);
    });

    testWidgets('pull-to-refresh recarga', (tester) async {
      final api = _Api()..list = three;
      await pumpList(tester, api, _owner);
      expect(api.listCalls, 1);
      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(api.listCalls, 2);
    });

    testWidgets('el FAB «Alta de proveedor» se decide por grants, no por rol', (
      tester,
    ) async {
      // Dueño: tiene todos los permisos.
      await pumpList(tester, _Api()..list = three, _owner);
      expect(find.text('Alta de proveedor'), findsOneWidget);
      // Contador con el permiso concedido.
      await pumpList(tester, _Api()..list = three, _accountant);
      expect(find.text('Alta de proveedor'), findsOneWidget);
      // Contador sin suppliers.create: no la ve.
      await pumpList(
        tester,
        _Api()..list = three,
        _accountantWith({Grants.suppliersRead}),
      );
      expect(find.text('Alta de proveedor'), findsNothing);
    });

    testWidgets('dueño nuevo sin proveedores: camino claro al primer alta', (
      tester,
    ) async {
      final api = _Api();
      await pumpList(tester, api, _owner);
      expect(find.text('Todavía no hay proveedores.'), findsOneWidget);
      expect(find.text('Da de alta tu primer proveedor'), findsOneWidget);
      await tester.tap(find.text('Da de alta tu primer proveedor'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSupplierScreen), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'),
        'Primer SA',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Destino registrado'),
        _registered,
      );
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();
      expect(api.calls, ['create|Primer SA|$_net|$_asset|$_registered']);
      expect(api.listCalls, 2);
      // El dueño sabe cuál es el siguiente paso: verificar.
      expect(
        find.text(
          'Proveedor creado: pendiente de verificación. Ábrelo y verifícalo '
          'para poder crear órdenes.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'contador sin alta y sin proveedores: sin botón, sin callejón',
      (tester) async {
        await pumpList(tester, _Api(), _accountantWith({Grants.suppliersRead}));
        expect(find.text('Todavía no hay proveedores.'), findsOneWidget);
        expect(find.text('Da de alta tu primer proveedor'), findsNothing);
        expect(
          find.text(
            'Pide al dueño de la empresa que dé de alta los proveedores.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('el FAB abre el alta y al volver refresca', (tester) async {
      final api = _Api()..list = three;
      await pumpList(tester, api, _accountant);
      await tester.tap(find.text('Alta de proveedor'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSupplierScreen), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'),
        'Nuevo SA',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Destino registrado'),
        _registered,
      );
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSupplierScreen), findsNothing);
      expect(api.listCalls, 2);
      expect(
        find.text('Proveedor creado: pendiente de verificación'),
        findsOneWidget,
      );
    });

    testWidgets('tocar una tarjeta abre el detalle', (tester) async {
      final api = _Api()..list = three;
      await pumpList(tester, api, _owner);
      await tester.tap(find.text('Alfa'));
      await tester.pumpAndSettle();
      expect(find.byType(SupplierDetailScreen), findsOneWidget);
      expect(api.detailCalls, 1);
    });
  });

  group('alta de proveedor', () {
    Future<void> pumpNew(WidgetTester tester, _Api api) async {
      _phone(tester);
      await tester.pumpWidget(MaterialApp(home: NewSupplierScreen(api: api)));
      await tester.pumpAndSettle();
    }

    testWidgets('red y activo vienen prellenados y son editables', (
      tester,
    ) async {
      await pumpNew(tester, _Api());
      expect(find.widgetWithText(TextField, _net), findsOneWidget);
      expect(find.widgetWithText(TextField, _asset), findsOneWidget);
      final dest = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Destino registrado'),
      );
      expect(dest.style?.fontFamily, 'monospace');
      await tester.enterText(find.widgetWithText(TextField, _asset), 'USDT');
      expect(find.widgetWithText(TextField, 'USDT'), findsOneWidget);
    });

    testWidgets('envía createSupplier con los valores del formulario', (
      tester,
    ) async {
      final api = _Api();
      await pumpNew(tester, api);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'),
        'Nuevo SA',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Destino registrado'),
        _registered,
      );
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();
      expect(api.calls, ['create|Nuevo SA|$_net|$_asset|$_registered']);
    });

    testWidgets('422: errores bajo cada campo y mensaje general', (
      tester,
    ) async {
      final api = _Api()
        ..actionError = _api(422, 'validation_failed', 'Datos inválidos.', {
          'name': 'Ya existe un proveedor con ese nombre.',
          'network': 'La red es obligatoria.',
          'asset': 'El activo es obligatorio.',
          'registeredDestination': 'El destino debe ser una dirección EVM válida (0x y 40 caracteres hexadecimales).',
        });
      await pumpNew(tester, api);
      await tester.enterText(find.widgetWithText(TextField, 'Nombre'), 'Dup');
      await tester.tap(find.text('Dar de alta'));
      await tester.pumpAndSettle();
      expect(find.text('Datos inválidos.'), findsOneWidget);
      expect(
        find.text('Ya existe un proveedor con ese nombre.'),
        findsOneWidget,
      );
      expect(find.text('La red es obligatoria.'), findsOneWidget);
      expect(find.text('El activo es obligatorio.'), findsOneWidget);
      expect(
        find.textContaining('El destino debe ser una dirección EVM válida'),
        findsOneWidget,
      );
      // Sigue en el formulario y el botón vuelve a estar disponible.
      expect(find.byType(NewSupplierScreen), findsOneWidget);
    });

    testWidgets('doble toque envía una sola vez', (tester) async {
      final api = _Api()..gate = Completer<void>();
      await pumpNew(tester, api);
      await tester.enterText(
        find.widgetWithText(TextField, 'Nombre'),
        'Nuevo SA',
      );
      await tester.tap(find.text('Dar de alta'));
      await tester.tap(find.text('Dar de alta'), warnIfMissed: false);
      await tester.pump();
      await tester.pump();
      expect(api.calls.length, 1);
      api.gate!.complete();
      await tester.pumpAndSettle();
    });
  });

  group('detalle de proveedor', () {
    Future<void> pumpDetail(WidgetTester tester, _Api api, Session s) async {
      _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: SupplierDetailScreen(
            key: UniqueKey(),
            api: api,
            session: s,
            supplierId: 's1',
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder dialogButton(String label) => _inDialog(
      find.ancestor(
        of: find.text(label),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );

    testWidgets('muestra datos, estado, destino y proveedor cargado', (
      tester,
    ) async {
      await pumpDetail(tester, _Api(), _owner);
      expect(find.text('Proveedor Demo'), findsOneWidget);
      expect(find.text('Verificado'), findsOneWidget);
      expect(find.textContaining(_net), findsWidgets);
      expect(find.textContaining(_asset), findsWidgets);
      expect(find.text(_registered), findsOneWidget);
    });

    testWidgets('error de carga con Reintentar', (tester) async {
      final api = _Api()
        ..detailError = _api(404, 'not_found', 'Proveedor no encontrado.');
      await pumpDetail(tester, api, _owner);
      expect(find.text('Proveedor no encontrado.'), findsOneWidget);
      api.detailError = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Proveedor Demo'), findsOneWidget);
    });

    testWidgets(
      'dueño: Verificar y Rechazar solo si está pendiente de verificación',
      (tester) async {
        await pumpDetail(
          tester,
          _Api()..detail = _detail(status: 'pending_verification'),
          _owner,
        );
        expect(find.text('Verificar'), findsOneWidget);
        expect(find.text('Rechazar'), findsOneWidget);
        expect(find.text('Solicitar cambio de cuenta'), findsNothing);

        await pumpDetail(tester, _Api()..detail = _detail(), _owner);
        expect(find.text('Verificar'), findsNothing);
        expect(find.text('Rechazar'), findsNothing);
        expect(find.text('Aprobar cambio'), findsNothing);
      },
    );

    testWidgets('contador no ve las acciones del dueño', (tester) async {
      await pumpDetail(
        tester,
        _Api()..detail = _detail(status: 'pending_verification'),
        _accountant,
      );
      expect(find.text('Verificar'), findsNothing);
      expect(find.text('Rechazar'), findsNothing);
      expect(find.text('Aprobar cambio'), findsNothing);
      expect(find.text('Rechazar cambio'), findsNothing);
      await pumpDetail(
        tester,
        _Api()..detail = _detail(pending: true),
        _accountant,
      );
      expect(find.text('Aprobar cambio'), findsNothing);
      expect(find.text('Rechazar cambio'), findsNothing);
    });

    testWidgets(
      'contador: Solicitar cambio solo si verificado y sin pendiente',
      (tester) async {
        await pumpDetail(tester, _Api()..detail = _detail(), _accountant);
        expect(find.text('Solicitar cambio de cuenta'), findsOneWidget);

        await pumpDetail(
          tester,
          _Api()..detail = _detail(status: 'pending_verification'),
          _accountant,
        );
        expect(find.text('Solicitar cambio de cuenta'), findsNothing);

        await pumpDetail(
          tester,
          _Api()..detail = _detail(status: 'rejected'),
          _accountant,
        );
        expect(find.text('Solicitar cambio de cuenta'), findsNothing);

        await pumpDetail(
          tester,
          _Api()..detail = _detail(pending: true),
          _accountant,
        );
        expect(find.text('Solicitar cambio de cuenta'), findsNothing);
      },
    );

    testWidgets('dueño: la solicitud pendiente se muestra con el diff', (
      tester,
    ) async {
      await pumpDetail(tester, _Api()..detail = _detail(pending: true), _owner);
      final diff = tester.widget<DestinationDiff>(find.byType(DestinationDiff));
      expect(diff.expected, _registered);
      expect(diff.actual, _proposed);
      expect(diff.expectedLabel, 'Cuenta registrada');
      expect(diff.actualLabel, 'Cuenta propuesta');
      expect(find.textContaining('Cambio de banco'), findsWidgets);
      expect(find.text('Aprobar cambio'), findsOneWidget);
      expect(find.text('Rechazar cambio'), findsOneWidget);
      expect(find.text('Verificar'), findsNothing);
    });

    testWidgets('historial de eventos en español con motivo', (tester) async {
      final api = _Api()
        ..detail = _detail(
          events: [
            SupplierEvent(id: '1', type: 'supplier_created', createdAt: _t),
            SupplierEvent(id: '2', type: 'supplier_verified', createdAt: _t),
            SupplierEvent(
              id: '3',
              type: 'destination_change_requested',
              reason: 'Cambio de banco',
              createdAt: _t,
            ),
            SupplierEvent(
              id: '4',
              type: 'destination_change_rejected',
              reason: 'No es la cuenta oficial',
              createdAt: _t,
            ),
            SupplierEvent(
              id: '5',
              type: 'destination_change_approved',
              createdAt: _t,
            ),
            SupplierEvent(
              id: '6',
              type: 'supplier_rejected',
              reason: 'Dudoso',
              createdAt: _t,
            ),
          ],
        );
      await pumpDetail(tester, api, _owner);
      await tester.scrollUntilVisible(
        find.text('Proveedor rechazado'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      for (final label in [
        'Proveedor dado de alta',
        'Proveedor verificado',
        'Cambio de cuenta solicitado',
        'Cambio de cuenta rechazado',
        'Cambio de cuenta aprobado',
        'Proveedor rechazado',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('Motivo: No es la cuenta oficial'), findsOneWidget);
      expect(find.text('Motivo: Dudoso'), findsOneWidget);
    });

    testWidgets('Verificar llama a verifySupplier y actualiza el estado', (
      tester,
    ) async {
      final api = _Api()..detail = _detail(status: 'pending_verification');
      await pumpDetail(tester, api, _owner);
      await tester.tap(find.text('Verificar'));
      await _settle(tester);
      expect(api.calls, ['verify|s1']);
      expect(find.text('Verificado'), findsOneWidget);
      expect(find.text('Verificar'), findsNothing);
    });

    testWidgets(
      'doble toque en Verificar: una sola llamada y botones deshabilitados',
      (tester) async {
        final api = _Api()
          ..detail = _detail(status: 'pending_verification')
          ..gate = Completer<void>();
        await pumpDetail(tester, api, _owner);
        await tester.tap(find.text('Verificar'));
        await tester.tap(find.text('Verificar'), warnIfMissed: false);
        await tester.pump();
        expect(api.calls.length, 1);
        final reject = tester.widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text('Rechazar'),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
        );
        expect(reject.onPressed, isNull);
        api.gate!.complete();
        await _settle(tester);
        expect(api.calls.length, 1);
      },
    );

    testWidgets('Rechazar proveedor exige motivo', (tester) async {
      final api = _Api()..detail = _detail(status: 'pending_verification');
      await pumpDetail(tester, api, _owner);
      await tester.tap(find.text('Rechazar'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Rechazar'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe un motivo.'), findsOneWidget);
      expect(api.calls, isEmpty);
      await tester.enterText(
        _inDialog(find.byType(TextFormField)),
        'Cuenta dudosa',
      );
      await tester.tap(dialogButton('Rechazar'));
      await _settle(tester);
      expect(api.calls, ['reject|s1|Cuenta dudosa']);
      expect(find.text('Rechazado'), findsOneWidget);
    });

    testWidgets(
      'Aprobar cambio: advierte, cancelar no llama y aprobar muestra el conteo',
      (tester) async {
        final api = _Api()
          ..detail = _detail(pending: true)
          ..blocked = 2;
        await pumpDetail(tester, api, _owner);
        await tester.tap(find.text('Aprobar cambio'));
        await tester.pumpAndSettle();
        expect(
          _inDialog(
            find.textContaining(
              'Las órdenes pendientes con la cuenta anterior quedarán bloqueadas',
            ),
          ),
          findsOneWidget,
        );
        await tester.tap(dialogButton('Cancelar'));
        await tester.pumpAndSettle();
        expect(api.calls, isEmpty);

        await tester.tap(find.text('Aprobar cambio'));
        await tester.pumpAndSettle();
        await tester.tap(dialogButton('Aprobar'));
        await _settle(tester);
        expect(api.calls, ['approve|s1|c1']);
        expect(find.text('Órdenes bloqueadas: 2'), findsOneWidget);
        await tester.tap(dialogButton('Cerrar'));
        await tester.pumpAndSettle();
        expect(find.text('Aprobar cambio'), findsNothing);
      },
    );

    testWidgets('Rechazar cambio exige motivo y llama con él', (tester) async {
      final api = _Api()..detail = _detail(pending: true);
      await pumpDetail(tester, api, _owner);
      await tester.tap(find.text('Rechazar cambio'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Rechazar'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe un motivo.'), findsOneWidget);
      expect(api.calls, isEmpty);
      await tester.enterText(
        _inDialog(find.byType(TextFormField)),
        'No coincide',
      );
      await tester.tap(dialogButton('Rechazar'));
      await _settle(tester);
      expect(api.calls, ['rejectChange|s1|c1|No coincide']);
    });

    testWidgets('409 se muestra tal cual y se refresca el detalle', (
      tester,
    ) async {
      final api = _Api()
        ..detail = _detail(pending: true)
        ..actionError = _api(
          409,
          'invalid_state',
          'La solicitud ya fue resuelta.',
        );
      await pumpDetail(tester, api, _owner);
      final before = api.detailCalls;
      await tester.tap(find.text('Aprobar cambio'));
      await tester.pumpAndSettle();
      await tester.tap(dialogButton('Aprobar'));
      await _settle(tester);
      expect(find.text('La solicitud ya fue resuelta.'), findsOneWidget);
      expect(api.detailCalls, greaterThan(before));
    });

    testWidgets(
      'contador: solicitar cambio con errores 422 por campo y luego éxito',
      (tester) async {
        final api = _Api()
          ..detail = _detail()
          ..actionError = _api(422, 'validation_failed', 'Revisa los datos.', {
            'newDestination': 'La cuenta nueva es igual a la registrada.',
            'reason': 'El motivo es obligatorio.',
          });
        await pumpDetail(tester, api, _accountant);
        await tester.tap(find.text('Solicitar cambio de cuenta'));
        await tester.pumpAndSettle();
        final newAccount = _inDialog(
          find.widgetWithText(TextField, 'Cuenta nueva'),
        );
        expect(
          tester.widget<TextField>(newAccount).style?.fontFamily,
          'monospace',
        );
        await tester.enterText(newAccount, _registered);
        await tester.tap(dialogButton('Solicitar'));
        await tester.pumpAndSettle();
        expect(
          find.text('La cuenta nueva es igual a la registrada.'),
          findsOneWidget,
        );
        expect(find.text('El motivo es obligatorio.'), findsOneWidget);
        expect(find.text('Revisa los datos.'), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);

        api.actionError = null;
        await tester.enterText(newAccount, _proposed);
        await tester.enterText(
          _inDialog(find.widgetWithText(TextField, 'Motivo')),
          'Cambio de banco',
        );
        await tester.tap(dialogButton('Solicitar'));
        await _settle(tester);
        expect(api.calls.last, 'request|s1|$_proposed|Cambio de banco');
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('Cambio de cuenta pendiente'), findsWidgets);
        expect(find.text('Solicitar cambio de cuenta'), findsNothing);
      },
    );

    testWidgets('contador: 409 al solicitar cambio se muestra tal cual', (
      tester,
    ) async {
      final api = _Api()
        ..detail = _detail()
        ..actionError = _api(
          409,
          'invalid_state',
          'Ya hay un cambio de cuenta pendiente.',
        );
      await pumpDetail(tester, api, _accountant);
      await tester.tap(find.text('Solicitar cambio de cuenta'));
      await tester.pumpAndSettle();
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, 'Cuenta nueva')),
        _proposed,
      );
      await tester.enterText(
        _inDialog(find.widgetWithText(TextField, 'Motivo')),
        'Cambio de banco',
      );
      await tester.tap(dialogButton('Solicitar'));
      await _settle(tester);
      expect(
        find.text('Ya hay un cambio de cuenta pendiente.'),
        findsOneWidget,
      );
    });

    testWidgets('sin desbordamiento a 360 dp con solicitud pendiente', (
      tester,
    ) async {
      await pumpDetail(tester, _Api()..detail = _detail(pending: true), _owner);
      expect(tester.takeException(), isNull);
    });
  });
}
