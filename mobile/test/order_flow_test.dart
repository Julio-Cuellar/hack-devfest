import 'dart:async';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/new_order_screen.dart';
import 'package:boveda_proto/screens/order_detail_screen.dart';
import 'package:boveda_proto/widgets/destination_diff.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime.utc(2026, 1, 1, 12);
const _registered = '0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d359';
const _altered = '0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d358';

Order _order({String requested = _registered, String status = 'pending'}) =>
    Order(
      id: 'o1',
      supplierId: 's1',
      supplierName: 'Proveedor Demo',
      amount: '1500.00',
      network: 'EVM · red de prueba (por confirmar)',
      asset: 'USDC (prueba)',
      requestedDestination: requested,
      registeredDestinationSnapshot: _registered,
      status: status,
      createdAt: _t,
      updatedAt: _t,
      events: [OrderEvent(id: 'e1', type: 'order_created', createdAt: _t)],
    );

Supplier _supplier(String id, String name, String status) => Supplier(
  id: id,
  name: name,
  network: 'EVM · red de prueba (por confirmar)',
  asset: 'USDC (prueba)',
  registeredDestination: _registered,
  status: status,
);

class _OrderApi extends Fake implements ApiClient {
  _OrderApi(this.current);

  Order current;
  int reviewCalls = 0;
  Completer<void>? gate;

  @override
  Future<Order> order(String id) async => current;

  @override
  Future<ReviewResult> review(String id) async {
    reviewCalls++;
    if (gate != null) await gate!.future;
    return ReviewResult(
      order: current,
      outcome: 'confirmed',
      integrationMode: 'simulated',
      integrationLabel: 'Simulación',
    );
  }
}

const _ownerPermissions = Permissions(
  createOrder: false,
  rejectOrder: true,
  requestReview: true,
);

Future<void> _pumpDetail(WidgetTester tester, _OrderApi api) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: OrderDetailScreen(
        api: api,
        permissions: _ownerPermissions,
        order: api.current,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _inDialog(Finder f) =>
    find.descendant(of: find.byType(AlertDialog), matching: f);

void main() {
  group('detalle de la orden', () {
    testWidgets('usa DestinationDiff con los dos destinos', (tester) async {
      final api = _OrderApi(_order(requested: _altered));
      await _pumpDetail(tester, api);
      final diff = tester.widget<DestinationDiff>(find.byType(DestinationDiff));
      expect(diff.expected, _registered);
      expect(diff.actual, _altered);
      expect(find.text('1 carácter distinto'), findsOneWidget);
      expect(
        find.text('El destino solicitado no coincide con el registrado.'),
        findsOneWidget,
      );
    });

    testWidgets('si coinciden, el diff dice Coinciden', (tester) async {
      await _pumpDetail(tester, _OrderApi(_order()));
      expect(find.text('Coinciden'), findsOneWidget);
    });

    testWidgets('Solicitar revisión pide confirmación con los datos', (
      tester,
    ) async {
      final api = _OrderApi(_order());
      await _pumpDetail(tester, api);
      await tester.tap(find.text('Solicitar revisión'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(_inDialog(find.textContaining('Proveedor Demo')), findsWidgets);
      expect(_inDialog(find.textContaining('1500.00')), findsWidgets);
      expect(_inDialog(find.textContaining('USDC (prueba)')), findsWidgets);
      expect(
        _inDialog(find.textContaining('EVM · red de prueba (por confirmar)')),
        findsWidgets,
      );
      expect(_inDialog(find.textContaining(_registered)), findsWidgets);
      expect(find.text('Cancelar'), findsOneWidget);
      expect(find.text('Confirmar revisión'), findsOneWidget);
      expect(api.reviewCalls, 0);
    });

    testWidgets('Cancelar no llama a review', (tester) async {
      final api = _OrderApi(_order());
      await _pumpDetail(tester, api);
      await tester.tap(find.text('Solicitar revisión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(api.reviewCalls, 0);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Detalle de la orden'), findsOneWidget);
    });

    testWidgets(
      'Confirmar llama a review una sola vez aunque se toque dos veces',
      (tester) async {
        final api = _OrderApi(_order())..gate = Completer<void>();
        await _pumpDetail(tester, api);
        await tester.tap(find.text('Solicitar revisión'));
        await tester.pumpAndSettle();
        final confirm = find.text('Confirmar revisión');
        await tester.tap(confirm);
        await tester.tap(confirm, warnIfMissed: false); // sin pump entre toques
        await tester.pump();
        await tester.pump();
        expect(api.reviewCalls, 1);
        api.gate!.complete();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(api.reviewCalls, 1);
        // La pantalla de detalle sigue viva y se muestra el resultado.
        expect(find.text('Resultado de la revisión'), findsOneWidget);
      },
    );

    testWidgets(
      'dos toques seguidos en Solicitar revisión abren un solo diálogo',
      (tester) async {
        final api = _OrderApi(_order());
        await _pumpDetail(tester, api);
        await tester.tap(find.text('Solicitar revisión'));
        await tester.tap(find.text('Solicitar revisión'), warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
      },
    );

    testWidgets(
      'Probar doble clic sigue lanzando dos revisiones sin confirmar',
      (tester) async {
        final api = _OrderApi(_order());
        await _pumpDetail(tester, api);
        await tester.ensureVisible(find.text('Probar doble clic'));
        await tester.tap(find.text('Probar doble clic'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(api.reviewCalls, 2);
        expect(find.text('Prueba de doble clic'), findsOneWidget);
      },
    );
  });

  group('nueva orden', () {
    Future<void> pumpNew(WidgetTester tester, List<Supplier> list) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(home: NewOrderScreen(api: _SuppliersApi(list))),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('el desplegable solo lista proveedores verificados', (
      tester,
    ) async {
      await pumpNew(tester, [
        _supplier('a', 'Alfa Verificado', 'verified'),
        _supplier('b', 'Beta Pendiente', 'pending_verification'),
        _supplier('c', 'Gamma Rechazado', 'rejected'),
      ]);
      await tester.tap(find.byType(DropdownButtonFormField<Supplier>));
      await tester.pumpAndSettle();
      expect(find.textContaining('Alfa Verificado'), findsWidgets);
      expect(find.textContaining('Beta Pendiente'), findsNothing);
      expect(find.textContaining('Gamma Rechazado'), findsNothing);
      expect(
        find.text(
          'No hay proveedores verificados. Pide al dueño que verifique uno.',
        ),
        findsNothing,
      );
    });

    testWidgets('sin verificados: mensaje y botón de enviar deshabilitado', (
      tester,
    ) async {
      await pumpNew(tester, [
        _supplier('b', 'Beta Pendiente', 'pending_verification'),
      ]);
      expect(
        find.text(
          'No hay proveedores verificados. Pide al dueño que verifique uno.',
        ),
        findsOneWidget,
      );
      final send = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Crear orden'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      expect(send.onPressed, isNull);
    });

    testWidgets('con verificados el botón de enviar está habilitado', (
      tester,
    ) async {
      await pumpNew(tester, [_supplier('a', 'Alfa Verificado', 'verified')]);
      final send = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Crear orden'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      expect(send.onPressed, isNotNull);
    });
  });
}

class _SuppliersApi extends Fake implements ApiClient {
  _SuppliersApi(this.list);

  final List<Supplier> list;

  @override
  Future<List<Supplier>> suppliers() async => list;
}
