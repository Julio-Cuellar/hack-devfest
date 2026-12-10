// El dueño da de alta proveedores y crea órdenes: la app lo decide por los
// permisos (`grants`) y por `permissions.createOrder` del servidor, no por rol.
import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/new_order_screen.dart';
import 'package:boveda_proto/screens/new_supplier_screen.dart';
import 'package:boveda_proto/screens/orders_screen.dart';
import 'package:boveda_proto/screens/suppliers_screen.dart';
import 'package:boveda_proto/widgets/destination_diff.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _t = DateTime.utc(2026, 12, 9, 22, 40);
const _registered = '0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d359';
const _net = 'EVM · red de prueba (por confirmar)';
const _asset = 'USDC (prueba)';

/// Permisos que devuelve el servidor nuevo para el dueño.
const _ownerPerms = Permissions(
  createOrder: true,
  rejectOrder: true,
  requestReview: true,
);

Session _owner({Permissions perms = _ownerPerms}) =>
    Session(role: 'owner', permissions: perms, grants: Grants.all.toSet());

Session _accountant(Set<String> grants, {bool createOrder = true}) => Session(
  role: 'accountant',
  permissions: Permissions(
    createOrder: createOrder,
    rejectOrder: false,
    requestReview: false,
  ),
  grants: grants,
);

Supplier _supplier(String id, String name, String status) => Supplier(
  id: id,
  name: name,
  network: _net,
  asset: _asset,
  registeredDestination: _registered,
  status: status,
  createdAt: _t,
);

Order _order(String id, {String status = 'pending', String? requested}) =>
    Order(
      id: id,
      supplierId: 's1',
      supplierName: 'Proveedor Demo',
      amount: '10.00',
      network: _net,
      asset: _asset,
      requestedDestination: requested ?? _registered,
      registeredDestinationSnapshot: _registered,
      status: status,
      reason: status == 'blocked'
          ? 'El destino solicitado no coincide con el registrado.'
          : null,
      createdAt: _t,
      updatedAt: _t,
      events: [OrderEvent(id: 'e$id', type: 'order_created', createdAt: _t)],
    );

class _Api extends Fake implements ApiClient {
  _Api({List<Order>? orders, List<Supplier>? suppliers})
    : orderList = orders ?? [],
      supplierList = suppliers ?? [];

  List<Order> orderList;
  List<Supplier> supplierList;
  final created = <String>[];

  @override
  Future<IntegrationStatus> integration() async => const IntegrationStatus(
    status: 'simulated',
    label: 'Simulación',
    operation: 'review',
    network: 'EVM',
  );

  @override
  Future<List<Order>> orders() async => List.of(orderList);

  @override
  Future<Order> order(String id) async =>
      orderList.firstWhere((o) => o.id == id);

  @override
  Future<List<Supplier>> suppliers() async => List.of(supplierList);

  @override
  Future<SupplierDetail> createSupplier({
    required String name,
    required String network,
    required String asset,
    required String registeredDestination,
  }) async {
    final s = _supplier(
      'n${supplierList.length}',
      name,
      'pending_verification',
    );
    supplierList.add(s);
    return SupplierDetail(supplier: s);
  }

  @override
  Future<Order> createOrder({
    required String supplierId,
    required String amount,
    required String requestedDestination,
  }) async {
    created.add('$supplierId|$amount|$requestedDestination');
    // El servidor compara con el catálogo y bloquea si no coincide.
    final blocked = requestedDestination != _registered;
    final o = _order(
      'o${orderList.length}',
      status: blocked ? 'blocked' : 'pending',
      requested: requestedDestination,
    );
    orderList.add(o);
    return o;
  }
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pumpOrders(WidgetTester tester, _Api api, Session s) async {
  _phone(tester);
  await tester.pumpWidget(
    MaterialApp(
      home: OrdersScreen(
        key: UniqueKey(),
        api: api,
        session: s,
        refreshInterval: const Duration(hours: 1),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('órdenes: «Nueva orden» se decide por permisos, no por rol', () {
    testWidgets('dueño con grants completos y permiso del servidor la ve', (
      tester,
    ) async {
      await _pumpOrders(tester, _Api(orders: [_order('o0')]), _owner());
      expect(find.text('Nueva orden'), findsOneWidget);
    });

    testWidgets('contador con grants completos la ve', (tester) async {
      await _pumpOrders(
        tester,
        _Api(orders: [_order('o0')]),
        _accountant(Grants.all.toSet()),
      );
      expect(find.text('Nueva orden'), findsOneWidget);
    });

    testWidgets('contador sin orders.create no la ve', (tester) async {
      await _pumpOrders(
        tester,
        _Api(orders: [_order('o0')]),
        _accountant({
          Grants.ordersRead,
          Grants.suppliersRead,
          Grants.suppliersCreate,
        }),
      );
      expect(find.text('Proveedor Demo'), findsOneWidget);
      expect(find.text('Nueva orden'), findsNothing);
    });

    testWidgets('sin suppliers.read tampoco: el formulario elige de la lista', (
      tester,
    ) async {
      await _pumpOrders(
        tester,
        _Api(orders: [_order('o0')]),
        _accountant({Grants.ordersRead, Grants.ordersCreate}),
      );
      expect(find.text('Nueva orden'), findsNothing);
    });

    testWidgets('si el servidor dice createOrder=false, el dueño no la ve', (
      tester,
    ) async {
      await _pumpOrders(
        tester,
        _Api(orders: [_order('o0')]),
        _owner(
          perms: const Permissions(
            createOrder: false,
            rejectOrder: true,
            requestReview: true,
          ),
        ),
      );
      expect(find.text('Nueva orden'), findsNothing);
    });
  });

  group('dueño nuevo: camino claro desde cero proveedores y cero órdenes', () {
    testWidgets('sin proveedores: «Da de alta tu primer proveedor» y vuelve', (
      tester,
    ) async {
      final api = _Api();
      await _pumpOrders(tester, api, _owner());
      expect(find.text('No hay órdenes todavía.'), findsOneWidget);
      expect(find.text('Da de alta tu primer proveedor'), findsOneWidget);
      expect(find.text('Crea tu primera orden'), findsNothing);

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

      // De vuelta: el proveedor quedó pendiente; el dueño debe verificarlo.
      expect(find.byType(NewSupplierScreen), findsNothing);
      expect(api.supplierList.single.status, 'pending_verification');
      expect(find.text('Ver proveedores'), findsOneWidget);
      expect(find.text('Da de alta tu primer proveedor'), findsNothing);
    });

    testWidgets('proveedor pendiente: el dueño es llevado a Proveedores', (
      tester,
    ) async {
      final api = _Api(
        suppliers: [_supplier('s1', 'Pendiente SA', 'pending_verification')],
      );
      await _pumpOrders(tester, api, _owner());
      expect(find.textContaining('Verifícalo'), findsOneWidget);
      await tester.tap(find.text('Ver proveedores'));
      await tester.pumpAndSettle();
      expect(find.byType(SuppliersScreen), findsOneWidget);
      expect(find.text('Pendiente SA'), findsOneWidget);
    });

    testWidgets('proveedor pendiente: el contador solo espera al dueño', (
      tester,
    ) async {
      final api = _Api(
        suppliers: [_supplier('s1', 'Pendiente SA', 'pending_verification')],
      );
      await _pumpOrders(tester, api, _accountant(Grants.all.toSet()));
      expect(
        find.textContaining('El dueño debe verificar uno'),
        findsOneWidget,
      );
      expect(find.text('Ver proveedores'), findsNothing);
    });

    testWidgets(
      'proveedor verificado: «Crea tu primera orden» abre el formulario',
      (tester) async {
        final api = _Api(
          suppliers: [_supplier('s1', 'Verificado SA', 'verified')],
        );
        await _pumpOrders(tester, api, _owner());
        expect(find.text('Crea tu primera orden'), findsOneWidget);
        await tester.tap(find.text('Crea tu primera orden'));
        await tester.pumpAndSettle();
        expect(find.byType(NewOrderScreen), findsOneWidget);
        expect(find.byType(DropdownButtonFormField<Supplier>), findsOneWidget);
      },
    );

    testWidgets(
      'sin permisos de alta ni de orden: mensaje simple con reintento',
      (tester) async {
        await _pumpOrders(
          tester,
          _Api(),
          _accountant({Grants.ordersRead}, createOrder: false),
        );
        expect(find.text('No hay órdenes todavía.'), findsOneWidget);
        expect(find.text('Da de alta tu primer proveedor'), findsNothing);
        expect(find.text('Crea tu primera orden'), findsNothing);
        expect(find.text('Reintentar'), findsOneWidget);
      },
    );
  });

  group('formulario de nueva orden', () {
    Future<void> pumpNew(
      WidgetTester tester,
      _Api api, {
      bool isOwner = false,
      bool canCreateSupplier = false,
    }) async {
      _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: NewOrderScreen(
            api: api,
            isOwner: isOwner,
            canCreateSupplier: canCreateSupplier,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('dueño sin proveedores: ofrece el alta desde el formulario', (
      tester,
    ) async {
      final api = _Api();
      await pumpNew(tester, api, isOwner: true, canCreateSupplier: true);
      expect(find.text('Da de alta tu primer proveedor'), findsOneWidget);
      await tester.ensureVisible(find.text('Da de alta tu primer proveedor'));
      await tester.tap(find.text('Da de alta tu primer proveedor'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSupplierScreen), findsOneWidget);
    });

    testWidgets(
      'dueño con proveedores sin verificar: no se le manda a pedirlo',
      (tester) async {
        final api = _Api(
          suppliers: [_supplier('s1', 'Pendiente SA', 'pending_verification')],
        );
        await pumpNew(tester, api, isOwner: true, canCreateSupplier: true);
        expect(
          find.text(
            'No hay proveedores verificados. Verifica uno desde Proveedores.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining('Pide al dueño'), findsNothing);
      },
    );

    testWidgets('contador conserva el mensaje de pedir la verificación', (
      tester,
    ) async {
      final api = _Api(
        suppliers: [_supplier('s1', 'Pendiente SA', 'pending_verification')],
      );
      await pumpNew(tester, api);
      expect(
        find.text(
          'No hay proveedores verificados. Pide al dueño que verifique uno.',
        ),
        findsOneWidget,
      );
    });
  });

  group('el dueño crea órdenes y el servidor decide el bloqueo', () {
    Future<void> create(WidgetTester tester, {required bool altered}) async {
      await tester.tap(find.text('Nueva orden'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<Supplier>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Verificado SA').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Importe'),
        '10.00',
      );
      await tester.tap(
        find.text(
          altered ? 'Usar destino alterado' : 'Usar destino registrado',
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Crear orden'));
      await tester.tap(find.text('Crear orden'));
      await tester.pumpAndSettle();
    }

    testWidgets('destino coincidente: orden pendiente', (tester) async {
      final api = _Api(
        orders: [_order('o-previa')],
        suppliers: [_supplier('s1', 'Verificado SA', 'verified')],
      );
      await _pumpOrders(tester, api, _owner());
      await create(tester, altered: false);
      expect(api.created.single, 's1|10.00|$_registered');
      expect(find.text('Orden creada: Pendiente'), findsOneWidget);
    });

    testWidgets('destino alterado: bloqueada, con ambos destinos y el motivo', (
      tester,
    ) async {
      final api = _Api(
        orders: [_order('o-previa')],
        suppliers: [_supplier('s1', 'Verificado SA', 'verified')],
      );
      await _pumpOrders(tester, api, _owner());
      await create(tester, altered: true);
      expect(find.text('Orden creada: Bloqueada'), findsOneWidget);

      // La nueva orden bloqueada está en la lista; su detalle lo explica.
      await tester.tap(find.text('Bloqueada').last);
      await tester.pumpAndSettle();
      final diff = tester.widget<DestinationDiff>(find.byType(DestinationDiff));
      expect(diff.expected, _registered);
      expect(diff.actual, isNot(_registered));
      expect(
        find.textContaining('El destino solicitado no coincide'),
        findsWidgets,
      );
      expect(find.textContaining('Motivo:'), findsOneWidget);
    });
  });
}
