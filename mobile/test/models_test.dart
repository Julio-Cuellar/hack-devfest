import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> orderJson({
  String requested = '0xAAA',
  String snapshot = '0xAAA',
  Object? events,
  bool includeEvents = true,
  Object amount = '1500.50',
}) => {
  'id': '11111111-1111-1111-1111-111111111111',
  'supplier': {
    'id': '22222222-2222-2222-2222-222222222222',
    'name': 'Proveedor Uno',
  },
  'amount': amount,
  'network': 'SEPOLIA',
  'asset': 'USDC',
  'requestedDestination': requested,
  'registeredDestinationSnapshot': snapshot,
  'status': 'pending',
  'reason': null,
  'reviewAttemptId': null,
  'createdAt': '2026-05-01T10:00:00Z',
  'updatedAt': '2026-05-01T10:05:00Z',
  if (includeEvents) 'events': events,
};

/// Devuelve el JSON de test/fixtures/`name` o null si aún no existe.
Object? fixture(String name) {
  final file = File('test/fixtures/$name');
  return file.existsSync() ? jsonDecode(file.readAsStringSync()) : null;
}

void main() {
  group('Order', () {
    test('parsea campos, proveedor anidado y fechas', () {
      final o = Order.fromJson(orderJson());
      expect(o.supplierId, '22222222-2222-2222-2222-222222222222');
      expect(o.supplierName, 'Proveedor Uno');
      expect(o.network, 'SEPOLIA');
      expect(o.asset, 'USDC');
      expect(o.status, 'pending');
      expect(o.reason, isNull);
      expect(o.reviewAttemptId, isNull);
      expect(o.createdAt, DateTime.utc(2026, 5, 1, 10));
      expect(o.updatedAt, DateTime.utc(2026, 5, 1, 10, 5));
    });

    test('amount se conserva como texto exacto', () {
      expect(Order.fromJson(orderJson(amount: '0.10')).amount, '0.10');
      expect(
        Order.fromJson(orderJson(amount: '12345678901234567890.123456789'))
            .amount,
        '12345678901234567890.123456789',
      );
    });

    test('events null, ausente o no lista queda en []', () {
      expect(Order.fromJson(orderJson(events: null)).events, isEmpty);
      expect(Order.fromJson(orderJson(includeEvents: false)).events, isEmpty);
    });

    test('events con datos, incluidos campos nulos', () {
      final o = Order.fromJson(
        orderJson(
          events: [
            {
              'id': 'e1',
              'type': 'created',
              'reason': null,
              'integrationReference': null,
              'integrationMode': null,
              'createdAt': '2026-05-01T10:00:00Z',
            },
            {
              'id': 'e2',
              'type': 'review_confirmed',
              'reason': 'ok',
              'integrationReference': 'ref-1',
              'integrationMode': 'simulated',
              'createdAt': '2026-05-01T10:06:00Z',
            },
          ],
        ),
      );
      expect(o.events, hasLength(2));
      expect(o.events[0].reason, isNull);
      expect(o.events[0].integrationMode, isNull);
      expect(o.events[1].integrationReference, 'ref-1');
      expect(o.events[1].integrationMode, 'simulated');
      expect(o.events[1].createdAt, DateTime.utc(2026, 5, 1, 10, 6));
    });

    test('destinationsDiffer es comparación exacta', () {
      expect(Order.fromJson(orderJson()).destinationsDiffer, isFalse);
      expect(
        Order.fromJson(orderJson(requested: '0xAAB')).destinationsDiffer,
        isTrue,
      );
      expect(
        Order.fromJson(orderJson(requested: '0xaaa')).destinationsDiffer,
        isTrue,
      );
      expect(
        Order.fromJson(orderJson(requested: '0xAAA ')).destinationsDiffer,
        isTrue,
      );
    });

    test('falta un campo obligatorio: FormatException', () {
      final json = orderJson()..remove('status');
      expect(() => Order.fromJson(json), throwsFormatException);
    });
  });

  group('Session, Supplier, IntegrationStatus', () {
    test('Session', () {
      final s = Session.fromJson({
        'role': 'accountant',
        'permissions': {
          'createOrder': true,
          'rejectOrder': false,
          'requestReview': false,
        },
      });
      expect(s.role, 'accountant');
      expect(s.permissions.createOrder, isTrue);
      expect(s.permissions.rejectOrder, isFalse);
      expect(s.permissions.requestReview, isFalse);
    });

    test('Supplier', () {
      final s = Supplier.fromJson({
        'id': 's1',
        'name': 'Proveedor',
        'network': 'SEPOLIA',
        'asset': 'USDC',
        'registeredDestination': '0xABC',
      });
      expect(s.registeredDestination, '0xABC');
    });

    test('IntegrationStatus', () {
      final i = IntegrationStatus.fromJson({
        'status': 'simulated',
        'label': 'Simulado',
        'operation': 'review_request',
        'network': 'SEPOLIA',
      });
      expect(i.status, 'simulated');
      expect(i.operation, 'review_request');
    });
  });

  group('ReviewResult', () {
    test('con result', () {
      final r = ReviewResult.fromJson({
        'order': orderJson(),
        'outcome': 'uncertain',
        'result': 'Sin respuesta',
        'integration': {'mode': 'simulated', 'label': 'Simulado'},
      });
      expect(r.outcome, 'uncertain');
      expect(r.result, 'Sin respuesta');
      expect(r.integrationMode, 'simulated');
      expect(r.integrationLabel, 'Simulado');
      expect(r.order.amount, '1500.50');
    });

    test('sin result', () {
      final r = ReviewResult.fromJson({
        'order': orderJson(),
        'outcome': 'confirmed',
        'integration': {'mode': 'simulated', 'label': 'Simulado'},
      });
      expect(r.result, isNull);
    });
  });

  group('ApiException', () {
    test('toString devuelve el mensaje', () {
      const e = ApiException(
        statusCode: 403,
        code: 'forbidden',
        message: 'No puedes.',
      );
      expect(e.toString(), 'No puedes.');
      expect(e.fields, isEmpty);
      expect(e.order, isNull);
    });
  });

  group('Proveedores (contrato de la ola)', () {
    final change = {
      'id': 'c1',
      'previousDestination': '0xAAA',
      'newDestination': '0xBBB',
      'reason': 'Cambio de banco',
      'status': 'pending',
      'decisionReason': null,
      'createdAt': '2026-12-09T22:40:40.360478Z',
      'decidedAt': null,
    };
    Map<String, dynamic> supplierJson({Object? pending, String? status}) => {
      'id': 's1',
      'name': 'Proveedor Demo',
      'network': 'EVM',
      'asset': 'USDC (prueba)',
      'registeredDestination': '0xAAA',
      'status': ?status,
      'createdAt': '2026-12-09T22:40:40.360478Z',
      'pendingChange': pending,
    };

    test('DestinationChange parsea campos y fechas opcionales', () {
      final c = DestinationChange.fromJson(change);
      expect(c.id, 'c1');
      expect(c.previousDestination, '0xAAA');
      expect(c.newDestination, '0xBBB');
      expect(c.reason, 'Cambio de banco');
      expect(c.status, 'pending');
      expect(c.decisionReason, isNull);
      expect(c.decidedAt, isNull);
      expect(c.createdAt.isUtc, isTrue);
      final d = DestinationChange.fromJson({
        ...change,
        'status': 'rejected',
        'decisionReason': 'No lo reconozco',
        'decidedAt': '2026-12-10T08:00:00Z',
      });
      expect(d.decisionReason, 'No lo reconozco');
      expect(d.decidedAt, DateTime.utc(2026, 12, 10, 8));
    });

    test('SupplierEvent parsea reason y changeId nulos', () {
      final e = SupplierEvent.fromJson({
        'id': 'e1',
        'type': 'supplier_created',
        'reason': null,
        'changeId': null,
        'createdAt': '2026-12-09T22:40:40Z',
      });
      expect(e.type, 'supplier_created');
      expect(e.reason, isNull);
      expect(e.changeId, isNull);
      final e2 = SupplierEvent.fromJson({
        'id': 'e2',
        'type': 'destination_change_requested',
        'reason': 'x',
        'changeId': 'c1',
        'createdAt': '2026-12-09T22:41:00Z',
      });
      expect(e2.changeId, 'c1');
      expect(e2.reason, 'x');
    });

    test('Supplier con status, createdAt y pendingChange', () {
      final s = Supplier.fromJson(
        supplierJson(status: 'pending_verification', pending: change),
      );
      expect(s.status, 'pending_verification');
      expect(s.isVerified, isFalse);
      expect(s.createdAt, DateTime.utc(2026, 12, 9, 22, 40, 40, 360, 478));
      expect(s.pendingChange?.newDestination, '0xBBB');
    });

    test('Supplier verificado y pendingChange nulo', () {
      final s = Supplier.fromJson(supplierJson(status: 'verified'));
      expect(s.isVerified, isTrue);
      expect(s.pendingChange, isNull);
    });

    test('Supplier tolera respuestas antiguas sin status ni createdAt', () {
      final s = Supplier.fromJson({
        'id': 's1',
        'name': 'Proveedor Demo',
        'network': 'EVM',
        'asset': 'USDC',
        'registeredDestination': '0xAAA',
      });
      expect(s.status, 'verified');
      expect(s.isVerified, isTrue);
      expect(s.createdAt, isNull);
      expect(s.pendingChange, isNull);
    });

    test('el constructor de Supplier conserva sus valores por defecto', () {
      const s = Supplier(
        id: 'a',
        name: 'n',
        network: 'x',
        asset: 'y',
        registeredDestination: 'z',
      );
      expect(s.status, 'verified');
      expect(s.isVerified, isTrue);
      expect(s.pendingChange, isNull);
    });

    test('SupplierDetail parsea eventos y cambios de cuenta', () {
      final d = SupplierDetail.fromJson({
        ...supplierJson(status: 'verified', pending: change),
        'events': [
          {
            'id': 'e1',
            'type': 'supplier_created',
            'reason': null,
            'changeId': null,
            'createdAt': '2026-12-09T22:40:40Z',
          },
          {
            'id': 'e2',
            'type': 'supplier_verified',
            'reason': null,
            'changeId': null,
            'createdAt': '2026-12-09T22:41:00Z',
          },
        ],
        'destinationChanges': [change],
      });
      expect(d.supplier.name, 'Proveedor Demo');
      expect(d.supplier.pendingChange?.id, 'c1');
      expect(d.events.map((e) => e.type), [
        'supplier_created',
        'supplier_verified',
      ]);
      expect(d.destinationChanges.single.status, 'pending');
    });

    test('SupplierDetail sin listas queda vacío', () {
      final d = SupplierDetail.fromJson(supplierJson(status: 'verified'));
      expect(d.events, isEmpty);
      expect(d.destinationChanges, isEmpty);
    });

    test('ChangeDecision parsea proveedor y blockedOrders', () {
      final r = ChangeDecision.fromJson({
        'supplier': {
          ...supplierJson(status: 'verified'),
          'events': [],
          'destinationChanges': [],
        },
        'blockedOrders': 2,
      });
      expect(r.blockedOrders, 2);
      expect(r.supplier.supplier.id, 's1');
    });
  });

  group('Asesor (contrato de la ola)', () {
    test('AdvisorStatus connected', () {
      final s = AdvisorStatus.fromJson({
        'status': 'connected',
        'llm': false,
        'label': 'Asesor sin modelo de IA: solo formulario guiado',
      });
      expect(s.connected, isTrue);
      expect(s.llm, isFalse);
      expect(s.label, contains('formulario guiado'));
      expect(
        AdvisorStatus.fromJson({
          'status': 'not_connected',
          'llm': false,
          'label': 'Asesor pendiente de conexión',
        }).connected,
        isFalse,
      );
    });

    test('AdvisorReply con semaphore nulo y advertencias', () {
      final r = AdvisorReply.fromJson({
        'action': 'clarify',
        'text': 'Usa el formulario guiado.',
        'semaphore': null,
        'kind': 'unknown',
        'warnings': ['llm_not_configured'],
      });
      expect(r.needsClarification, isTrue);
      expect(r.semaphore, isNull);
      expect(r.kind, 'unknown');
      expect(r.warnings, ['llm_not_configured']);
    });

    test('AdvisorReply answer sin advertencias', () {
      final r = AdvisorReply.fromJson({
        'action': 'answer',
        'text': 'Texto',
        'semaphore': 'red',
        'kind': 'tienda',
      });
      expect(r.needsClarification, isFalse);
      expect(r.semaphore, 'red');
      expect(r.warnings, isEmpty);
    });

    test('AdvisorForm.store omite los opcionales ausentes', () {
      final f = AdvisorForm.store(
        cashPrice: '7999.00',
        payment: '149.00',
        periodicity: 'semanal',
        numberOfPayments: 104,
      );
      expect(f.json, {
        'kind': 'tienda',
        'cashPrice': '7999.00',
        'payment': '149.00',
        'periodicity': 'semanal',
        'numberOfPayments': 104,
      });
    });

    test('AdvisorForm.store con todos los campos', () {
      final f = AdvisorForm.store(
        product: 'TV',
        cashPrice: '7999.00',
        downPayment: '0',
        payment: '149.00',
        periodicity: 'semanal',
        numberOfPayments: 104,
        initialFee: '0',
        periodicFee: '10.00',
      );
      expect(f.json['product'], 'TV');
      expect(f.json['downPayment'], '0');
      expect(f.json['initialFee'], '0');
      expect(f.json['periodicFee'], '10.00');
    });

    test('AdvisorForm.loan: importes como texto y banderas por defecto', () {
      final f = AdvisorForm.loan(
        lenderName: 'Prestamista',
        offeredAmount: '3000.00',
        depositedAmount: '2100.00',
        totalToPay: '3600.00',
        termDays: 7,
      );
      expect(f.json, {
        'kind': 'prestamo',
        'lenderName': 'Prestamista',
        'offeredAmount': '3000.00',
        'depositedAmount': '2100.00',
        'totalToPay': '3600.00',
        'termDays': 7,
        'asksAdvance': false,
        'asksContacts': false,
        'asksPhotos': false,
        'pressure': false,
      });
      final g = AdvisorForm.loan(
        lenderName: 'P',
        legalName: 'P SA de CV',
        offeredAmount: '1',
        depositedAmount: '1',
        totalToPay: '1',
        termDays: 1,
        pressure: true,
      );
      expect(g.json['legalName'], 'P SA de CV');
      expect(g.json['pressure'], isTrue);
    });

    test('AdvisorForm.collection', () {
      expect(AdvisorForm.collection().json, {'kind': 'cobranza'});
    });

    test('AdvisorImage.toJson', () {
      expect(
        const AdvisorImage(mediaType: 'image/png', dataBase64: 'AAAA').toJson(),
        {'mediaType': 'image/png', 'dataBase64': 'AAAA'},
      );
    });
  });

  group('Autenticación (contrato login y registro)', () {
    const userJson = {
      'id': 'u1',
      'email': 'ana@empresa.mx',
      'displayName': 'Ana Pérez',
      'role': 'accountant',
      'createdAt': '2026-12-09T05:30:00Z',
    };

    test('AuthUser.fromJson y toJson hacen ida y vuelta', () {
      final u = AuthUser.fromJson(Map<String, dynamic>.from(userJson));
      expect(u.id, 'u1');
      expect(u.email, 'ana@empresa.mx');
      expect(u.displayName, 'Ana Pérez');
      expect(u.role, 'accountant');
      expect(u.createdAt, DateTime.utc(2026, 12, 9, 5, 30));
      final again = AuthUser.fromJson(u.toJson());
      expect(again.toJson(), u.toJson());
      expect(again.createdAt, u.createdAt);
    });

    test('AuthUser tolera createdAt ausente y no lo serializa', () {
      final u = AuthUser.fromJson({
        'id': 'u1',
        'email': 'a@b.mx',
        'displayName': 'Ana',
        'role': 'owner',
      });
      expect(u.createdAt, isNull);
      expect(u.toJson().containsKey('createdAt'), isFalse);
    });

    test('AuthUser exige id, email, displayName y role', () {
      for (final key in ['id', 'email', 'displayName', 'role']) {
        final json = Map<String, dynamic>.from(userJson)..remove(key);
        expect(() => AuthUser.fromJson(json), throwsFormatException);
      }
    });

    test('AuthSession.fromJson parsea token, vencimiento y usuario', () {
      final s = AuthSession.fromJson({
        'token': 'bvs_abc',
        'expiresAt': '2099-12-10T05:30:00Z',
        'user': userJson,
      });
      expect(s.token, 'bvs_abc');
      expect(s.expiresAt, DateTime.utc(2099, 12, 10, 5, 30));
      expect(s.user.email, 'ana@empresa.mx');
      expect(s.isExpired, isFalse);
    });

    test('AuthSession.isExpired es verdadero si expiresAt <= ahora', () {
      AuthSession at(DateTime t) => AuthSession(
        token: 'bvs_x',
        expiresAt: t,
        user: AuthUser.fromJson(Map<String, dynamic>.from(userJson)),
      );
      expect(at(DateTime.now().subtract(const Duration(seconds: 1))).isExpired,
          isTrue);
      expect(at(DateTime.now().add(const Duration(hours: 1))).isExpired,
          isFalse);
    });

    test('AuthSession exige token, expiresAt y user', () {
      final full = {
        'token': 'bvs_abc',
        'expiresAt': '2099-12-10T05:30:00Z',
        'user': userJson,
      };
      for (final key in ['token', 'expiresAt', 'user']) {
        final json = Map<String, dynamic>.from(full)..remove(key);
        expect(() => AuthSession.fromJson(json), throwsA(anything));
      }
    });

    test('AuthSession.toString no revela el token', () {
      final s = AuthSession.fromJson({
        'token': 'bvs_secreto',
        'expiresAt': '2099-12-10T05:30:00Z',
        'user': userJson,
      });
      expect(s.toString(), isNot(contains('bvs_secreto')));
    });

    const perms = {
      'createOrder': true,
      'rejectOrder': false,
      'requestReview': false,
    };

    test('Session.fromJson con user presente', () {
      final s = Session.fromJson({
        'role': 'accountant',
        'permissions': perms,
        'user': userJson,
      });
      expect(s.user, isNotNull);
      expect(s.user!.displayName, 'Ana Pérez');
    });

    test('Session.fromJson tolera user ausente o nulo (tokens demo)', () {
      expect(
        Session.fromJson({'role': 'owner', 'permissions': perms}).user,
        isNull,
      );
      expect(
        Session.fromJson({
          'role': 'owner',
          'permissions': perms,
          'user': null,
        }).user,
        isNull,
      );
    });

    test('Session sigue construyéndose sin user', () {
      const s = Session(
        role: 'owner',
        permissions: Permissions(
          createOrder: false,
          rejectOrder: true,
          requestReview: true,
        ),
      );
      expect(s.user, isNull);
    });
  });

  group('fixtures reales', () {
    test('me_owner / me_accountant', () {
      final owner = fixture('me_owner.json');
      final acc = fixture('me_accountant.json');
      if (owner == null || acc == null) {
        markTestSkipped('sin fixtures');
        return;
      }
      final o = Session.fromJson(owner as Map<String, dynamic>);
      expect(o.role, 'owner');
      expect(o.permissions.requestReview, isTrue);
      expect(o.permissions.createOrder, isFalse);
      final a = Session.fromJson(acc as Map<String, dynamic>);
      expect(a.role, 'accountant');
      expect(a.permissions.createOrder, isTrue);
    });

    test('order_detail_a: bloqueada con destinos distintos y eventos', () {
      final j = fixture('order_detail_a.json');
      if (j == null) {
        markTestSkipped('sin fixtures');
        return;
      }
      final o = Order.fromJson(j as Map<String, dynamic>);
      expect(o.status, 'blocked');
      expect(o.destinationsDiffer, isTrue);
      expect(o.events, isNotEmpty);
    });

    test('order_detail_b: destinos iguales', () {
      final j = fixture('order_detail_b.json');
      if (j == null) {
        markTestSkipped('sin fixtures');
        return;
      }
      final o = Order.fromJson(j as Map<String, dynamic>);
      expect(o.destinationsDiffer, isFalse);
      expect(o.events, isNotEmpty);
    });

    test('orders_list: sin events y amount texto', () {
      final j = fixture('orders_list.json');
      if (j == null) {
        markTestSkipped('sin fixtures');
        return;
      }
      final items = (j as Map<String, dynamic>)['items'] as List;
      expect(items, isNotEmpty);
      for (final item in items) {
        final o = Order.fromJson(item as Map<String, dynamic>);
        expect(o.events, isEmpty);
        expect((item)['amount'], isA<String>());
      }
    });

    test('review_confirmed', () {
      final j = fixture('review_confirmed.json');
      if (j == null) {
        markTestSkipped('sin fixtures');
        return;
      }
      final r = ReviewResult.fromJson(j as Map<String, dynamic>);
      expect(r.outcome, 'confirmed');
      expect(r.integrationMode, isNotEmpty);
    });
  });
}
