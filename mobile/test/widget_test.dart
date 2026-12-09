import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/main.dart';
import 'package:boveda_proto/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime.utc(2026, 1, 1, 12);

Order _order(String id, String status, {String requested = 'abc1'}) => Order(
  id: id,
  supplierId: 's1',
  supplierName: 'Proveedor $id',
  amount: '100.50',
  network: 'Tron',
  asset: 'USDT',
  requestedDestination: requested,
  registeredDestinationSnapshot: 'abc0',
  status: status,
  createdAt: _t,
  updatedAt: _t,
  events: [OrderEvent(id: 'e$id', type: 'order_created', createdAt: _t)],
);

class FakeApi implements ApiClient {
  FakeApi(this.role);

  final String role;
  final orderList = [
    _order('A', 'pending', requested: 'abc0'),
    _order('B', 'blocked'),
  ];

  @override
  Future<Session> me() async => Session(
    role: role,
    permissions: Permissions(
      createOrder: role == 'accountant',
      rejectOrder: role == 'owner',
      requestReview: role == 'owner',
    ),
  );

  @override
  Future<IntegrationStatus> integration() async => const IntegrationStatus(
    status: 'simulated',
    label: 'Etiqueta del servidor',
    operation: 'review',
    network: 'Tron',
  );

  @override
  Future<List<Supplier>> suppliers() async => const [];

  @override
  Future<List<Order>> orders() async => orderList;

  @override
  Future<Order> order(String id) async =>
      orderList.firstWhere((o) => o.id == id);

  @override
  Future<Order> createOrder({
    required String supplierId,
    required String amount,
    required String requestedDestination,
  }) => throw UnimplementedError();

  @override
  Future<Order> reject(String id, String reason) => throw UnimplementedError();

  @override
  Future<ReviewResult> review(String id) => throw UnimplementedError();

  @override
  Future<SupplierDetail> supplier(String id) => throw UnimplementedError();

  @override
  Future<SupplierDetail> createSupplier({
    required String name,
    required String network,
    required String asset,
    required String registeredDestination,
  }) => throw UnimplementedError();

  @override
  Future<SupplierDetail> verifySupplier(String id) =>
      throw UnimplementedError();

  @override
  Future<SupplierDetail> rejectSupplier(String id, String reason) =>
      throw UnimplementedError();

  @override
  Future<SupplierDetail> requestDestinationChange(
    String id, {
    required String newDestination,
    required String reason,
  }) => throw UnimplementedError();

  @override
  Future<ChangeDecision> approveDestinationChange(String id, String changeId) =>
      throw UnimplementedError();

  @override
  Future<ChangeDecision> rejectDestinationChange(
    String id,
    String changeId,
    String reason,
  ) => throw UnimplementedError();

  @override
  Future<AdvisorStatus> advisorStatus() => throw UnimplementedError();

  @override
  Future<AdvisorReply> advise({
    List<String> messages = const [],
    AdvisorImage? image,
    AdvisorForm? form,
  }) => throw UnimplementedError();
}

Future<void> _enter(WidgetTester tester, String card) async {
  tester.view.physicalSize = const Size(360, 1000); // ancho de teléfono
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(BovedaApp(clientFor: FakeApi.new));
  await tester.tap(find.text(card));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Continuar a las órdenes'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continuar a las órdenes'));
  await tester.pumpAndSettle();
}

Finder _button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

void main() {
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
  });

  testWidgets('muestra la pantalla de rol', (tester) async {
    await tester.pumpWidget(BovedaApp(clientFor: FakeApi.new));
    expect(find.text('Entrar como Dueño'), findsOneWidget);
    expect(find.text('Entrar como Contador'), findsOneWidget);
  });

  testWidgets('la lista muestra las órdenes y el chip Bloqueada', (
    tester,
  ) async {
    await _enter(tester, 'Entrar como Dueño');
    expect(find.text('Proveedor A'), findsOneWidget);
    expect(find.text('Proveedor B'), findsOneWidget);
    expect(find.text('Bloqueada'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Etiqueta del servidor'), findsOneWidget);
  });

  testWidgets('dueño: orden bloqueada con revisión deshabilitada', (
    tester,
  ) async {
    await _enter(tester, 'Entrar como Dueño');
    await tester.tap(find.text('Proveedor B'));
    await tester.pumpAndSettle();
    final review = tester.widget<ButtonStyleButton>(
      _button('Solicitar revisión'),
    );
    expect(review.onPressed, isNull);
    expect(find.text('Destino alterado: bloqueada'), findsOneWidget);
    expect(
      tester.widget<ButtonStyleButton>(_button('Probar doble clic')).onPressed,
      isNotNull,
    );
  });

  testWidgets('contador: no hay botón Solicitar revisión', (tester) async {
    await _enter(tester, 'Entrar como Contador');
    await tester.tap(find.text('Proveedor B'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle de la orden'), findsOneWidget);
    expect(find.text('Solicitar revisión'), findsNothing);
    expect(find.text('Probar doble clic'), findsNothing);
  });
}
