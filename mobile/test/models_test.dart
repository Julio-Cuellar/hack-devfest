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
