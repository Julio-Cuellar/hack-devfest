import 'dart:async';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/orders_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime.utc(2026, 1, 1, 12);

Order _order(
  String id,
  String status, {
  String amount = '100.50',
  String asset = 'USDT',
}) => Order(
  id: id,
  supplierId: 's1',
  supplierName: 'Proveedor $id',
  amount: amount,
  network: 'Tron',
  asset: asset,
  requestedDestination: 'abc0',
  registeredDestinationSnapshot: 'abc0',
  status: status,
  createdAt: _t,
  updatedAt: _t,
  events: [OrderEvent(id: 'e$id', type: 'order_created', createdAt: _t)],
);

class FakeApi extends Fake implements ApiClient {
  FakeApi(this.list);

  List<Order> list;
  int ordersCalls = 0;
  bool failOrders = false;
  Completer<List<Order>>? gate;

  @override
  Future<IntegrationStatus> integration() async => const IntegrationStatus(
    status: 'simulated',
    label: 'Etiqueta del servidor',
    operation: 'review',
    network: 'Tron',
  );

  @override
  Future<List<Order>> orders() {
    ordersCalls++;
    if (failOrders) {
      return Future.error(
        const ApiException(
          statusCode: 0,
          code: 'network_error',
          message: 'No se pudo conectar',
        ),
      );
    }
    final g = gate;
    if (g != null) return g.future;
    return Future.value(List.of(list));
  }

  @override
  Future<Order> order(String id) async => list.firstWhere((o) => o.id == id);
}

final _session = Session(
  role: 'accountant',
  permissions: const Permissions(
    createOrder: true,
    rejectOrder: false,
    requestReview: false,
  ),
  grants: Grants.all.toSet(),
);

Future<void> _show(
  WidgetTester tester,
  FakeApi api, {
  Duration refreshInterval = const Duration(seconds: 5),
}) async {
  tester.view.physicalSize = const Size(360, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: OrdersScreen(
        api: api,
        session: _session,
        refreshInterval: refreshInterval,
      ),
    ),
  );
  // Sin pumpAndSettle: así casi no avanza el reloj simulado.
  await tester.pump();
  await tester.pump();
}

List<Order> _mixed() => [
  _order('A', 'pending', amount: '0.10'),
  _order('B', 'pending', amount: '0.20'),
  _order('C', 'blocked', amount: '999.00'),
  _order('D', 'review_requested', amount: '5.00'),
  _order('E', 'rejected', amount: '6.00'),
  _order('F', 'review_in_progress', amount: '7.00'),
  _order('G', 'review_unconfirmed', amount: '8.00'),
];

void main() {
  group('resumen', () {
    testWidgets('contadores por estado', (tester) async {
      await _show(tester, FakeApi(_mixed()));
      expect(find.text('Pendientes: 2'), findsOneWidget);
      expect(find.text('Bloqueadas: 1'), findsOneWidget);
      expect(find.text('Revisión solicitada: 1'), findsOneWidget);
      expect(find.text('Rechazadas: 1'), findsOneWidget);
      expect(find.text('Otras: 2'), findsOneWidget);
    });

    testWidgets('importe pendiente suma decimales exactos solo de pending', (
      tester,
    ) async {
      await _show(tester, FakeApi(_mixed()));
      expect(find.text('Importe pendiente'), findsOneWidget);
      // 0.10 + 0.20 con double daria 0.30000000000000004
      expect(find.text('0.30 USDT'), findsOneWidget);
      expect(find.textContaining('999'), findsNWidgets(1)); // solo la tarjeta
    });

    testWidgets('agrupa por activo cuando hay más de uno', (tester) async {
      await _show(
        tester,
        FakeApi([
          _order('A', 'pending', amount: '100.505', asset: 'USDT'),
          _order('B', 'pending', amount: '200', asset: 'USDT'),
          _order('C', 'pending', amount: '1.245', asset: 'USDC'),
          _order('D', 'blocked', amount: '50.00', asset: 'DAI'),
        ]),
      );
      expect(find.text('300.51 USDT'), findsOneWidget); // 300.505 redondea
      expect(find.text('1.25 USDC'), findsOneWidget);
      expect(find.textContaining('DAI'), findsOneWidget); // solo la tarjeta
    });

    testWidgets('sin pendientes muestra 0.00', (tester) async {
      await _show(tester, FakeApi([_order('A', 'blocked')]));
      expect(find.text('0.00'), findsOneWidget);
    });
  });

  group('filtro', () {
    testWidgets('filtra sin volver a pedir datos y vuelve a Todas', (
      tester,
    ) async {
      final api = FakeApi(_mixed());
      await _show(tester, api);
      expect(api.ordersCalls, 1);
      await tester.tap(find.widgetWithText(FilterChip, 'Bloqueadas'));
      await tester.pumpAndSettle();
      expect(find.text('Proveedor C'), findsOneWidget);
      expect(find.text('Proveedor A'), findsNothing);
      expect(api.ordersCalls, 1);
      await tester.tap(find.widgetWithText(FilterChip, 'Todas'));
      await tester.pumpAndSettle();
      expect(find.text('Proveedor A'), findsOneWidget);
      expect(api.ordersCalls, 1);
    });

    testWidgets('Otras agrupa revisión en curso y sin confirmar', (
      tester,
    ) async {
      await _show(tester, FakeApi(_mixed()));
      await tester.tap(find.widgetWithText(FilterChip, 'Otras'));
      await tester.pumpAndSettle();
      expect(find.text('Proveedor F'), findsOneWidget);
      expect(find.text('Proveedor G'), findsOneWidget);
      expect(find.text('Proveedor A'), findsNothing);
    });

    testWidgets('filtro sin resultados muestra el mensaje', (tester) async {
      await _show(tester, FakeApi([_order('A', 'pending')]));
      await tester.tap(find.widgetWithText(FilterChip, 'Rechazadas'));
      await tester.pumpAndSettle();
      expect(find.text('No hay órdenes con este filtro.'), findsOneWidget);
      expect(find.text('Proveedor A'), findsNothing);
    });
  });

  group('actualización automática', () {
    testWidgets('cada 5 s por defecto, en silencio y conserva el filtro', (
      tester,
    ) async {
      final api = FakeApi(_mixed());
      await _show(tester, api);
      await tester.tap(find.widgetWithText(FilterChip, 'Bloqueadas'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(api.ordersCalls, 1);

      api.list = [..._mixed(), _order('H', 'blocked', amount: '1.00')];
      api.gate = Completer<List<Order>>();
      await tester.pump(const Duration(seconds: 4));
      expect(api.ordersCalls, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(api.ordersCalls, 2);
      // En vuelo: sin spinner y con los datos anteriores a la vista.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Proveedor C'), findsOneWidget);

      api.gate!.complete(List.of(api.list));
      await tester.pump();
      await tester.pump();
      expect(find.text('Proveedor H'), findsOneWidget);
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Bloqueadas'))
            .selected,
        isTrue,
      );
    });

    testWidgets('si falla conserva los datos y avisa sin conexión', (
      tester,
    ) async {
      final api = FakeApi(_mixed());
      await _show(tester, api);
      api.failOrders = true;
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('Sin conexión, reintentando…'), findsOneWidget);
      expect(find.text('Proveedor A'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      api.failOrders = false;
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(find.text('Sin conexión, reintentando…'), findsNothing);
      expect(api.ordersCalls, 3);
    });

    testWidgets('no se solapa si la petición anterior sigue en vuelo', (
      tester,
    ) async {
      final api = FakeApi(_mixed());
      await _show(tester, api);
      api.gate = Completer<List<Order>>();
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      expect(api.ordersCalls, 2);
      api.gate!.complete(const []);
      await tester.pump();
    });

    testWidgets('etiqueta Actualizado hace N s', (tester) async {
      await _show(tester, FakeApi(_mixed()));
      expect(find.text('Actualizado hace 0 s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Actualizado hace 3 s'), findsOneWidget);
    });

    testWidgets('pausa en segundo plano y refresca al volver', (tester) async {
      final api = FakeApi(_mixed());
      await _show(tester, api);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 12));
      expect(api.ordersCalls, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(api.ordersCalls, 2);
      await tester.pump(const Duration(seconds: 5));
      expect(api.ordersCalls, 3);
    });

    testWidgets('pausa con otra pantalla encima y refresca al volver', (
      tester,
    ) async {
      final api = FakeApi(_mixed());
      await _show(tester, api);
      await tester.tap(find.text('Proveedor A'));
      await tester.pumpAndSettle();
      expect(find.text('Detalle de la orden'), findsOneWidget);
      await tester.pump(const Duration(seconds: 12));
      expect(api.ordersCalls, 1);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(api.ordersCalls, 2); // refresco al volver
      await tester.pump(const Duration(seconds: 5));
      expect(api.ordersCalls, 3); // el temporizador se reanudó
    });

    testWidgets('el intervalo es configurable', (tester) async {
      final api = FakeApi(_mixed());
      await _show(
        tester,
        api,
        refreshInterval: const Duration(milliseconds: 500),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(api.ordersCalls, 2);
    });

    testWidgets('dispose cancela el temporizador', (tester) async {
      final api = FakeApi(_mixed());
      await _show(tester, api);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
      expect(api.ordersCalls, 1);
    });
  });

  group('barra superior', () {
    testWidgets('acciones Proveedores y Asesor de créditos', (tester) async {
      await _show(tester, FakeApi(_mixed()));
      expect(find.byTooltip('Proveedores'), findsOneWidget);
      expect(find.byTooltip('Asesor de créditos'), findsOneWidget);
      expect(find.byTooltip('Cambiar de rol'), findsOneWidget);
    });
  });
}
