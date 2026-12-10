import 'dart:convert';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/auth_controller.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/main.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/login_screen.dart';
import 'package:boveda_proto/screens/orders_screen.dart';
import 'package:boveda_proto/widgets/account_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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
    // Token de demostración: conserva todos los permisos.
    grants: Grants.all.toSet(),
  );

  @override
  Future<AuthSession> register({
    required String email,
    required String password,
    required String displayName,
    String? role,
    String? inviteCode,
  }) => throw UnimplementedError();

  @override
  Future<TeamOverview> team() => throw UnimplementedError();

  @override
  Future<TeamInvitation> createInvitation(
    String email,
    Iterable<String> permissions,
  ) => throw UnimplementedError();

  @override
  Future<TeamMember> updateMemberPermissions(
    String id,
    Iterable<String> permissions,
  ) => throw UnimplementedError();

  @override
  Future<void> removeMember(String id) => throw UnimplementedError();

  @override
  Future<void> revokeInvitation(String id) => throw UnimplementedError();

  @override
  Future<AuthSession> login({
    required String email,
    required String password,
  }) => throw UnimplementedError();

  @override
  Future<void> logout() => throw UnimplementedError();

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

  group('extraActions y selector de rol en OrdersScreen', () {
    Future<void> open(WidgetTester tester, OrdersScreen screen) async {
      tester.view.physicalSize = const Size(600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.pumpAndSettle();
    }

    final session = Session(
      role: 'owner',
      permissions: const Permissions(
        createOrder: false,
        rejectOrder: true,
        requestReview: true,
      ),
      grants: Grants.all.toSet(),
    );

    testWidgets('sin extraActions todo queda como antes', (tester) async {
      await open(tester, OrdersScreen(api: FakeApi('owner'), session: session));
      expect(find.byTooltip('Cambiar de rol'), findsOneWidget);
      expect(find.byTooltip('Proveedores'), findsOneWidget);
    });

    testWidgets('extraActions se añade al final de la barra', (tester) async {
      await open(
        tester,
        OrdersScreen(
          api: FakeApi('owner'),
          session: session,
          extraActions: const [Text('EXTRA')],
        ),
      );
      expect(find.text('EXTRA'), findsOneWidget);
      final extra = tester.getTopLeft(find.text('EXTRA')).dx;
      final advisor = tester
          .getTopLeft(find.byTooltip('Asesor de créditos'))
          .dx;
      expect(extra, greaterThan(advisor));
    });

    testWidgets('showRoleSwitch: false oculta el selector de rol', (
      tester,
    ) async {
      await open(
        tester,
        OrdersScreen(
          api: FakeApi('owner'),
          session: session,
          showRoleSwitch: false,
        ),
      );
      expect(find.byTooltip('Cambiar de rol'), findsNothing);
      expect(find.byTooltip('Proveedores'), findsOneWidget);
    });
  });

  group('flujo de sesión (AuthController)', () {
    const user = AuthUser(
      id: 'u1',
      email: 'ana@empresa.mx',
      displayName: 'Ana Pérez',
      role: 'accountant',
    );
    AuthSession authSession({String token = 'bvs_t'}) => AuthSession(
      token: token,
      expiresAt: DateTime.now().add(const Duration(hours: 4)),
      user: user,
    );

    final meJson = {
      'role': 'accountant',
      'permissions': {
        'createOrder': true,
        'rejectOrder': false,
        'requestReview': false,
      },
      'user': user.toJson(),
      'grants': Grants.all,
    };

    http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

    /// Servidor falso del dominio. [unauthorizedPaths] responden 401.
    ({AuthController auth, List<String> calls}) makeAuth({
      Set<String> unauthorizedPaths = const {},
      Object? meBody,
    }) {
      final calls = <String>[];
      late final AuthController auth;
      auth = AuthController(
        store: MemorySessionStore(),
        clientFor: (token) => ApiClient(
          baseUrl: 'http://localhost:8080',
          token: token,
          onUnauthorized: () => auth.handleUnauthorized(),
          httpClient: MockClient((req) async {
            calls.add('${req.method} ${req.url.path}');
            if (unauthorizedPaths.contains(req.url.path)) {
              return json({
                'error': {'code': 'unauthorized', 'message': 'No autorizado.'},
              }, 401);
            }
            switch (req.url.path) {
              case '/api/me':
                return json(meBody ?? meJson);
              case '/api/orders':
                return json({'items': <Object>[]});
              case '/api/integration/tangem':
                return json({
                  'status': 'simulated',
                  'label': 'Simulado',
                  'operation': 'review',
                  'network': 'Tron',
                });
              case '/api/auth/logout':
                return http.Response('', 204);
            }
            return http.Response('', 404);
          }),
        ),
      );
      addTearDown(auth.dispose);
      return (auth: auth, calls: calls);
    }

    Future<void> boot(WidgetTester tester, AuthController auth) async {
      tester.view.physicalSize = const Size(600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(BovedaApp(clientFor: FakeApi.new, auth: auth));
    }

    testWidgets('restoring muestra un spinner', (tester) async {
      final c = makeAuth();
      await boot(tester, c.auth);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.text('Entrar como Dueño'), findsNothing);
    });

    testWidgets('signedOut muestra el inicio de sesión con salida a demo', (
      tester,
    ) async {
      final c = makeAuth();
      await c.auth.restore(); // sin sesión guardada
      await boot(tester, c.auth);
      expect(find.byType(LoginScreen), findsOneWidget);
      final login = tester.widget<LoginScreen>(find.byType(LoginScreen));
      expect(login.onDemo, isNotNull);
      login.onDemo!();
      await tester.pumpAndSettle();
      expect(c.auth.status, AuthStatus.demo);
      expect(find.text('Entrar como Dueño'), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('demo: «Volver al inicio de sesión» regresa al login', (
      tester,
    ) async {
      final c = makeAuth();
      c.auth.enterDemo();
      await boot(tester, c.auth);
      expect(find.text('Volver al inicio de sesión'), findsOneWidget);
      await tester.ensureVisible(find.text('Volver al inicio de sesión'));
      await tester.tap(find.text('Volver al inicio de sesión'));
      await tester.pumpAndSettle();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('LoginScreen recibe un cliente sin token y onAuthenticated', (
      tester,
    ) async {
      final c = makeAuth();
      await c.auth.restore();
      await boot(tester, c.auth);
      final login = tester.widget<LoginScreen>(find.byType(LoginScreen));
      login.onAuthenticated(authSession());
      await tester.pumpAndSettle();
      expect(c.auth.status, AuthStatus.signedIn);
      expect(find.byType(OrdersScreen), findsOneWidget);
    });

    testWidgets('signedIn: órdenes con AccountMenu y sin selector de rol', (
      tester,
    ) async {
      final c = makeAuth();
      await c.auth.signIn(authSession());
      await boot(tester, c.auth);
      await tester.pumpAndSettle();
      expect(find.byType(OrdersScreen), findsOneWidget);
      final menu = tester.widget<AccountMenu>(find.byType(AccountMenu));
      expect(menu.user.email, 'ana@empresa.mx');
      expect(find.byTooltip('Cambiar de rol'), findsNothing);
      expect(find.text('Entrar como Dueño'), findsNothing);
      final orders = tester.widget<OrdersScreen>(find.byType(OrdersScreen));
      expect(orders.session.role, 'accountant');
      expect(orders.session.permissions.createOrder, isTrue);
      expect(orders.session.user!.displayName, 'Ana Pérez');
    });

    testWidgets('signedIn tras restore no vuelve a pedir me()', (tester) async {
      final c = makeAuth();
      await c.auth.signIn(authSession());
      await c.auth.restore();
      c.calls.clear();
      await boot(tester, c.auth);
      await tester.pumpAndSettle();
      expect(c.calls.where((x) => x == 'GET /api/me'), isEmpty);
      expect(find.byType(OrdersScreen), findsOneWidget);
    });

    testWidgets('«Cerrar sesión» llama a logout y vuelve al login', (
      tester,
    ) async {
      final c = makeAuth();
      await c.auth.signIn(authSession());
      await boot(tester, c.auth);
      await tester.pumpAndSettle();
      final menu = tester.widget<AccountMenu>(find.byType(AccountMenu));
      await tester.runAsync(menu.onSignOut);
      await tester.pumpAndSettle();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(OrdersScreen), findsNothing);
      expect(c.calls, contains('POST /api/auth/logout'));
    });

    testWidgets('un 401 en la sesión vuelve al login con aviso', (
      tester,
    ) async {
      final c = makeAuth(unauthorizedPaths: {'/api/orders'});
      await c.auth.signIn(authSession());
      await boot(tester, c.auth);
      await tester.pumpAndSettle();
      expect(c.auth.status, AuthStatus.signedOut);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(
        find.text('Tu sesión terminó. Inicia sesión de nuevo.'),
        findsOneWidget,
      );
    });

    testWidgets('el 401 cierra también las pantallas apiladas', (tester) async {
      final c = makeAuth();
      await c.auth.signIn(authSession());
      await boot(tester, c.auth);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Proveedores'));
      await tester.pumpAndSettle();
      expect(find.byType(OrdersScreen), findsNothing); // tapada por la nueva
      c.auth.handleUnauthorized();
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Proveedores'), findsNothing);
    });

    testWidgets('sesión sin perfil: lo pide a me() y muestra las órdenes', (
      tester,
    ) async {
      final c = makeAuth();
      await c.auth.signIn(authSession()); // sin me() previo
      await boot(tester, c.auth);
      await tester.pumpAndSettle();
      expect(c.calls, contains('GET /api/me'));
      expect(find.byType(OrdersScreen), findsOneWidget);
    });

    testWidgets('si me() falla por red, ofrece reintentar y cerrar sesión', (
      tester,
    ) async {
      final auth = AuthController(
        store: MemorySessionStore(),
        clientFor: (t) => ApiClient(
          baseUrl: 'http://localhost:8080',
          token: t,
          httpClient: MockClient((_) async => http.Response('', 500)),
        ),
      );
      addTearDown(auth.dispose);
      await auth.signIn(authSession());
      await boot(tester, auth);
      await tester.pumpAndSettle();
      expect(find.byType(OrdersScreen), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(AccountMenu), findsOneWidget);
    });
  });
}
