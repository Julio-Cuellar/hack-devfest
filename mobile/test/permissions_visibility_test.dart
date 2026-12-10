import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/auth_controller.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/main.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/orders_screen.dart';
import 'package:boveda_proto/screens/supplier_detail_screen.dart';
import 'package:boveda_proto/screens/suppliers_screen.dart';
import 'package:boveda_proto/screens/team_screen.dart';
import 'package:boveda_proto/widgets/account_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _t = DateTime.utc(2026, 1, 1, 12);

Session _accountant(Set<String> grants) => Session(
  role: 'accountant',
  permissions: const Permissions(
    createOrder: true,
    rejectOrder: false,
    requestReview: false,
  ),
  grants: grants,
);

Session _owner([Set<String> grants = const {}]) => Session(
  role: 'owner',
  permissions: const Permissions(
    createOrder: false,
    rejectOrder: true,
    requestReview: true,
  ),
  grants: grants,
);

Order _order(String id) => Order(
  id: id,
  supplierId: 's1',
  supplierName: 'Proveedor $id',
  amount: '10.00',
  network: 'Tron',
  asset: 'USDT',
  requestedDestination: 'abc0',
  registeredDestinationSnapshot: 'abc0',
  status: 'pending',
  createdAt: _t,
  updatedAt: _t,
);

Supplier _supplier({String status = 'verified'}) => Supplier(
  id: 's1',
  name: 'Proveedor Demo',
  network: 'Tron',
  asset: 'USDT',
  registeredDestination: '0xAAA',
  status: status,
  createdAt: _t,
);

class _Api extends Fake implements ApiClient {
  int ordersCalls = 0, integrationCalls = 0, suppliersCalls = 0;

  @override
  Future<IntegrationStatus> integration() async {
    integrationCalls++;
    return const IntegrationStatus(
      status: 'simulated',
      label: 'Simulación',
      operation: 'review',
      network: 'Tron',
    );
  }

  @override
  Future<List<Order>> orders() async {
    ordersCalls++;
    return [_order('A')];
  }

  @override
  Future<List<Supplier>> suppliers() async {
    suppliersCalls++;
    return [_supplier()];
  }

  @override
  Future<SupplierDetail> supplier(String id) async =>
      SupplierDetail(supplier: _supplier());
}

void _phone(WidgetTester tester, [Size size = const Size(360, 800)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<_Api> _orders(WidgetTester tester, Session session) async {
  _phone(tester);
  final api = _Api();
  await tester.pumpWidget(
    MaterialApp(
      home: OrdersScreen(
        api: api,
        session: session,
        refreshInterval: const Duration(hours: 1),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return api;
}

void main() {
  group('órdenes: cada acción aparece solo si el permiso lo permite', () {
    testWidgets('contador con todos los permisos ve todo', (tester) async {
      await _orders(tester, _accountant(Grants.all.toSet()));
      expect(find.text('Proveedor A'), findsOneWidget);
      expect(find.text('Nueva orden'), findsOneWidget);
      expect(find.byTooltip('Proveedores'), findsOneWidget);
      expect(find.byTooltip('Asesor de créditos'), findsOneWidget);
    });

    testWidgets('solo orders.read: lista, sin alta, proveedores ni asesor', (
      tester,
    ) async {
      final api = await _orders(tester, _accountant({Grants.ordersRead}));
      expect(api.ordersCalls, 1);
      expect(find.text('Proveedor A'), findsOneWidget);
      expect(find.text('Nueva orden'), findsNothing);
      expect(find.byTooltip('Proveedores'), findsNothing);
      expect(find.byTooltip('Asesor de créditos'), findsNothing);
    });

    testWidgets('orders.create sin suppliers.read: no hay alta de orden', (
      tester,
    ) async {
      // El formulario necesita la lista de proveedores para elegir uno.
      await _orders(
        tester,
        _accountant({Grants.ordersRead, Grants.ordersCreate}),
      );
      expect(find.text('Nueva orden'), findsNothing);
    });

    testWidgets('orders.create con suppliers.read: sí hay alta de orden', (
      tester,
    ) async {
      await _orders(
        tester,
        _accountant({
          Grants.ordersRead,
          Grants.ordersCreate,
          Grants.suppliersRead,
        }),
      );
      expect(find.text('Nueva orden'), findsOneWidget);
    });

    testWidgets('advisor.use aislado: solo el asesor', (tester) async {
      await _orders(tester, _accountant({Grants.advisorUse}));
      expect(find.byTooltip('Asesor de créditos'), findsOneWidget);
      expect(find.byTooltip('Proveedores'), findsNothing);
    });

    testWidgets('sin ningún permiso: estado vacío claro y ninguna llamada', (
      tester,
    ) async {
      final api = await _orders(tester, _accountant({}));
      expect(
        find.textContaining('Tu cuenta todavía no tiene permisos'),
        findsOneWidget,
      );
      expect(api.ordersCalls, 0);
      expect(api.integrationCalls, 0);
      expect(find.text('Nueva orden'), findsNothing);
      expect(find.byTooltip('Proveedores'), findsNothing);
      expect(find.byTooltip('Asesor de créditos'), findsNothing);
      expect(find.text('Reintentar'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('solo suppliers.read: mensaje de órdenes y acceso a '
        'proveedores', (tester) async {
      final api = await _orders(tester, _accountant({Grants.suppliersRead}));
      expect(
        find.text('No tienes permiso para ver las órdenes.'),
        findsOneWidget,
      );
      expect(api.ordersCalls, 0);
      expect(find.byTooltip('Proveedores'), findsOneWidget);
    });

    testWidgets('el dueño ve todo aunque grants venga vacío', (tester) async {
      await _orders(tester, _owner());
      expect(find.text('Proveedor A'), findsOneWidget);
      expect(find.byTooltip('Proveedores'), findsOneWidget);
      expect(find.byTooltip('Asesor de créditos'), findsOneWidget);
    });
  });

  group('proveedores', () {
    Future<_Api> list(WidgetTester tester, Session s) async {
      _phone(tester);
      final api = _Api();
      await tester.pumpWidget(
        MaterialApp(
          home: SuppliersScreen(api: api, session: s),
        ),
      );
      await tester.pumpAndSettle();
      return api;
    }

    testWidgets('alta de proveedor solo con suppliers.create', (tester) async {
      await list(tester, _accountant({Grants.suppliersRead}));
      expect(find.text('Proveedor Demo'), findsOneWidget);
      expect(find.text('Alta de proveedor'), findsNothing);
    });

    testWidgets('con suppliers.create aparece el alta', (tester) async {
      await list(
        tester,
        _accountant({Grants.suppliersRead, Grants.suppliersCreate}),
      );
      expect(find.text('Alta de proveedor'), findsOneWidget);
    });

    testWidgets('sin suppliers.read: estado vacío y sin llamar al servidor', (
      tester,
    ) async {
      final api = await list(tester, _accountant({Grants.suppliersCreate}));
      expect(
        find.text('No tienes permiso para ver los proveedores.'),
        findsOneWidget,
      );
      expect(api.suppliersCalls, 0);
      expect(find.text('Alta de proveedor'), findsNothing);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('el dueño ve la lista sin depender de grants', (tester) async {
      await list(tester, _owner());
      expect(find.text('Proveedor Demo'), findsOneWidget);
    });

    testWidgets('detalle: pedir cambio de cuenta solo con changes.request', (
      tester,
    ) async {
      Future<void> detail(Session s) async {
        _phone(tester);
        await tester.pumpWidget(
          MaterialApp(
            home: SupplierDetailScreen(
              key: UniqueKey(),
              api: _Api(),
              session: s,
              supplierId: 's1',
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await detail(_accountant({Grants.suppliersRead}));
      expect(find.text('Proveedor Demo'), findsWidgets);
      expect(find.text('Solicitar cambio de cuenta'), findsNothing);

      await detail(_accountant({Grants.suppliersRead, Grants.changesRequest}));
      expect(find.text('Solicitar cambio de cuenta'), findsOneWidget);
    });
  });

  group('menú de cuenta y Equipo', () {
    const user = AuthUser(
      id: 'u',
      email: 'dueno@empresa.mx',
      displayName: 'Dueña Demo',
      role: 'owner',
    );

    Future<void> menu(WidgetTester tester, {VoidCallback? onOpenTeam}) async {
      _phone(tester);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                AccountMenu(
                  user: user,
                  onSignOut: () async {},
                  onOpenTeam: onOpenTeam,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.tap(find.byType(AccountMenu));
      await tester.pumpAndSettle();
    }

    testWidgets('sin onOpenTeam no hay entrada Equipo', (tester) async {
      await menu(tester);
      expect(find.text('Equipo'), findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });

    testWidgets('con onOpenTeam hay entrada Equipo que la invoca', (
      tester,
    ) async {
      var opened = 0;
      await menu(tester, onOpenTeam: () => opened++);
      expect(find.text('Equipo'), findsOneWidget);
      await tester.tap(find.text('Equipo'));
      await tester.pumpAndSettle();
      expect(opened, 1);
    });
  });

  group('sesión real: Equipo solo para el dueño', () {
    Map<String, dynamic> fx(String name) =>
        jsonDecode(File('test/fixtures/$name').readAsStringSync())
            as Map<String, dynamic>;

    http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

    AuthController make(AuthSession saved, Map<String, dynamic> me) {
      late final AuthController auth;
      auth = AuthController(
        store: MemorySessionStore(saved),
        clientFor: (token) => ApiClient(
          baseUrl: 'http://localhost:8080',
          token: token,
          onUnauthorized: () => auth.handleUnauthorized(),
          httpClient: MockClient((req) async {
            switch (req.url.path) {
              case '/api/me':
                return json(me);
              case '/api/orders':
                return json({'items': <Object>[]});
              case '/api/integration/tangem':
                return json({
                  'status': 'simulated',
                  'label': 'Simulación',
                  'operation': 'review',
                  'network': 'Tron',
                });
              case '/api/team':
                return json(fx('mt_team.json'));
            }
            return http.Response('', 404);
          }),
        ),
      );
      addTearDown(auth.dispose);
      return auth;
    }

    Future<void> boot(WidgetTester tester, AuthController auth) async {
      _phone(tester);
      await auth.restore();
      await tester.pumpWidget(BovedaApp(clientFor: (_) => _Api(), auth: auth));
      await tester.pumpAndSettle();
    }

    testWidgets('el dueño abre Equipo desde el menú de cuenta', (tester) async {
      final auth = make(
        AuthSession.fromJson(fx('mt_auth_session_owner.json')),
        fx('mt_me_owner.json'),
      );
      await boot(tester, auth);
      expect(find.byType(OrdersScreen), findsOneWidget);
      await tester.tap(find.byType(AccountMenu));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Equipo'));
      await tester.pumpAndSettle();
      expect(find.byType(TeamScreen), findsOneWidget);
      expect(find.text('Ana Pérez'), findsOneWidget);
    });

    testWidgets('el contador no ve la entrada Equipo', (tester) async {
      final auth = make(
        AuthSession.fromJson(fx('mt_auth_session_accountant.json')),
        fx('mt_me_accountant.json'),
      );
      await boot(tester, auth);
      await tester.tap(find.byType(AccountMenu));
      await tester.pumpAndSettle();
      expect(find.text('Cerrar sesión'), findsOneWidget);
      expect(find.text('Equipo'), findsNothing);
    });

    testWidgets('contador con permisos de lectura: sin alta ni asesor', (
      tester,
    ) async {
      final auth = make(
        AuthSession.fromJson(fx('mt_auth_session_accountant.json')),
        fx('mt_me_accountant.json'),
      );
      await boot(tester, auth);
      expect(find.byTooltip('Proveedores'), findsOneWidget);
      expect(find.byTooltip('Asesor de créditos'), findsNothing);
      expect(find.text('Nueva orden'), findsNothing);
    });
  });
}
