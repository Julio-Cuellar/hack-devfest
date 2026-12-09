import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const base = 'http://localhost:8080';
const id = '11111111-1111-1111-1111-111111111111';

Map<String, dynamic> orderJson({Object? events, String status = 'pending'}) => {
  'id': id,
  'supplier': {'id': 'sup-1', 'name': 'Proveedor Uno'},
  'amount': '1500.50',
  'network': 'SEPOLIA',
  'asset': 'USDC',
  'requestedDestination': '0xAAA',
  'registeredDestinationSnapshot': '0xAAA',
  'status': status,
  'reason': null,
  'reviewAttemptId': null,
  'createdAt': '2026-05-01T10:00:00Z',
  'updatedAt': '2026-05-01T10:05:00Z',
  'events': events,
};

Object? fixture(String name) {
  final file = File('test/fixtures/$name');
  return file.existsSync() ? jsonDecode(file.readAsStringSync()) : null;
}

String fixtureText(String name) =>
    File('test/fixtures/$name').readAsStringSync();

http.Response jsonResponse(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class Captured {
  late http.BaseRequest request;
  String body = '';
}

ApiClient clientFor(
  http.Response Function(http.Request) handler, [
  Captured? cap,
]) => ApiClient(
  baseUrl: base,
  token: 'tok-123',
  httpClient: MockClient((req) async {
    if (cap != null) {
      cap.request = req;
      cap.body = req.body;
    }
    return handler(req);
  }),
);

Future<ApiException> failure(Future<Object?> Function() call) async {
  try {
    await call();
  } on ApiException catch (e) {
    return e;
  }
  fail('Se esperaba ApiException');
}

void main() {
  group('contrato: verbo, ruta y cabeceras', () {
    final cases =
        <String, (String, String, Future<Object?> Function(ApiClient), Object)>{
          'me': (
            'GET',
            '/api/me',
            (c) => c.me(),
            {
              'role': 'owner',
              'permissions': {
                'createOrder': false,
                'rejectOrder': true,
                'requestReview': true,
              },
            },
          ),
          'integration': (
            'GET',
            '/api/integration/tangem',
            (c) => c.integration(),
            {
              'status': 'simulated',
              'label': 'Simulado',
              'operation': 'review_request',
              'network': 'SEPOLIA',
            },
          ),
          'suppliers': (
            'GET',
            '/api/suppliers',
            (c) => c.suppliers(),
            {'items': []},
          ),
          'orders': ('GET', '/api/orders', (c) => c.orders(), {'items': []}),
          'order': ('GET', '/api/orders/$id', (c) => c.order(id), orderJson()),
          'createOrder': (
            'POST',
            '/api/orders',
            (c) => c.createOrder(
              supplierId: 's',
              amount: '1',
              requestedDestination: '0x',
            ),
            orderJson(),
          ),
          'reject': (
            'POST',
            '/api/orders/$id/reject',
            (c) => c.reject(id, 'motivo'),
            orderJson(),
          ),
          'review': (
            'POST',
            '/api/orders/$id/review',
            (c) => c.review(id),
            {
              'order': orderJson(),
              'outcome': 'confirmed',
              'integration': {'mode': 'simulated', 'label': 'Simulado'},
            },
          ),
        };

    cases.forEach((name, spec) {
      test(name, () async {
        final cap = Captured();
        final client = clientFor(
          (_) => jsonResponse(
            spec.$4,
            spec.$1 == 'POST' && name == 'createOrder' ? 201 : 200,
          ),
          cap,
        );
        await spec.$3(client);
        expect(cap.request.method, spec.$1);
        expect(cap.request.url.toString(), '$base${spec.$2}');
        expect(cap.request.headers['Authorization'], 'Bearer tok-123');
        expect(cap.request.headers['Accept'], 'application/json');
        expect(
          cap.request.headers['Content-Type'],
          contains('application/json'),
        );
      });
    });

    test('la barra final de baseUrl no duplica la ruta', () async {
      final cap = Captured();
      final client = ApiClient(
        baseUrl: '$base/',
        token: 't',
        httpClient: MockClient((req) async {
          cap.request = req;
          return jsonResponse({'items': []}, 200);
        }),
      );
      await client.orders();
      expect(cap.request.url.toString(), '$base/api/orders');
    });
  });

  group('cuerpos de petición', () {
    test('createOrder envía amount como texto', () async {
      final cap = Captured();
      final client = clientFor((_) => jsonResponse(orderJson(), 201), cap);
      await client.createOrder(
        supplierId: 'sup-1',
        amount: '1500.50',
        requestedDestination: '0xAAA',
      );
      expect(jsonDecode(cap.body), {
        'supplierId': 'sup-1',
        'amount': '1500.50',
        'requestedDestination': '0xAAA',
      });
      expect(cap.body, contains('"amount":"1500.50"'));
    });

    test('reject envía reason', () async {
      final cap = Captured();
      final client = clientFor(
        (_) => jsonResponse(orderJson(status: 'rejected'), 200),
        cap,
      );
      final o = await client.reject(id, 'Destino sospechoso');
      expect(jsonDecode(cap.body), {'reason': 'Destino sospechoso'});
      expect(o.status, 'rejected');
    });

    test('review se envía sin cuerpo', () async {
      final cap = Captured();
      final client = clientFor(
        (_) => jsonResponse({
          'order': orderJson(),
          'outcome': 'confirmed',
          'integration': {'mode': 'simulated', 'label': 'Simulado'},
        }, 200),
        cap,
      );
      await client.review(id);
      expect(cap.body, isEmpty);
    });

    test('un id con caracteres especiales se codifica', () async {
      final cap = Captured();
      final client = clientFor((_) => jsonResponse(orderJson(), 200), cap);
      await client.order('a/b c');
      expect(cap.request.url.path, '/api/orders/a%2Fb%20c');
    });
  });

  group('parseo de respuestas', () {
    test('orders: items sin events', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'items': [orderJson(), orderJson()..remove('events')],
        }, 200),
      );
      final list = await client.orders();
      expect(list, hasLength(2));
      expect(list.every((o) => o.events.isEmpty), isTrue);
      expect(list.first.amount, '1500.50');
    });

    test('order: detalle con events', () async {
      final client = clientFor(
        (_) => jsonResponse(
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
            ],
          ),
          200,
        ),
      );
      final o = await client.order(id);
      expect(o.events.single.type, 'created');
    });

    test('suppliers', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'items': [
            {
              'id': 's1',
              'name': 'A',
              'network': 'SEPOLIA',
              'asset': 'USDC',
              'registeredDestination': '0xAAA',
            },
          ],
        }, 200),
      );
      final s = await client.suppliers();
      expect(s.single.name, 'A');
    });

    test('respuesta con acentos se decodifica como UTF-8', () async {
      final client = ApiClient(
        baseUrl: base,
        token: 't',
        httpClient: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'error': {
                  'code': 'forbidden',
                  'message': 'Tu rol no puede ejecutar esta acción.',
                },
              }),
            ),
            403,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      final e = await failure(() => client.me());
      expect(e.message, 'Tu rol no puede ejecutar esta acción.');
    });
  });

  group('errores HTTP', () {
    test('401', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {'code': 'unauthorized', 'message': 'Token no válido.'},
        }, 401),
      );
      final e = await failure(() => client.me());
      expect(e.statusCode, 401);
      expect(e.code, 'unauthorized');
      expect(e.message, 'Token no válido.');
      expect(e.fields, isEmpty);
      expect(e.order, isNull);
    });

    test('403', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'forbidden',
            'message': 'Tu rol no puede ejecutar esta acción.',
          },
        }, 403),
      );
      final e = await failure(() => client.reject(id, 'x'));
      expect(e.statusCode, 403);
      expect(e.code, 'forbidden');
    });

    test('404', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {'code': 'not_found', 'message': 'Orden no encontrada.'},
        }, 404),
      );
      final e = await failure(() => client.order(id));
      expect(e.code, 'not_found');
    });

    test('409 trae la orden actual', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'invalid_state',
            'message': 'La orden está bloqueada.',
          },
          'order': orderJson(status: 'blocked'),
        }, 409),
      );
      final e = await failure(() => client.review(id));
      expect(e.statusCode, 409);
      expect(e.code, 'invalid_state');
      expect(e.order, isNotNull);
      expect(e.order!.status, 'blocked');
      expect(e.order!.id, id);
    });

    test('422 con fields como lista de {field, message}', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'validation_failed',
            'message': 'Hay campos no válidos.',
            'fields': [
              {
                'field': 'amount',
                'message': 'El importe debe ser mayor que cero.',
              },
              {'field': 'requestedDestination', 'message': 'Obligatorio.'},
            ],
          },
        }, 422),
      );
      final e = await failure(
        () => client.createOrder(
          supplierId: 's',
          amount: '0',
          requestedDestination: '',
        ),
      );
      expect(e.statusCode, 422);
      expect(e.code, 'validation_failed');
      expect(e.fields, {
        'amount': 'El importe debe ser mayor que cero.',
        'requestedDestination': 'Obligatorio.',
      });
    });

    test('422 con fields como mapa también se acepta', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'validation_failed',
            'message': 'Hay campos no válidos.',
            'fields': {'amount': 'Inválido.'},
          },
        }, 422),
      );
      final e = await failure(() => client.reject(id, ''));
      expect(e.fields, {'amount': 'Inválido.'});
    });

    test('422 sin fields (JSON ilegible en el servidor)', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'validation_failed',
            'message': 'El cuerpo de la petición no es válido.',
          },
        }, 422),
      );
      final e = await failure(() => client.reject(id, ''));
      expect(e.fields, isEmpty);
    });

    test('503 tangem_not_connected con orden', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'tangem_not_connected',
            'message': 'Tangem pendiente de conexión',
          },
          'order': orderJson(),
        }, 503),
      );
      final e = await failure(() => client.review(id));
      expect(e.statusCode, 503);
      expect(e.code, 'tangem_not_connected');
      expect(e.order, isNotNull);
    });

    test('500 con formato de error', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'internal_error',
            'message': 'Ocurrió un error interno.',
          },
        }, 500),
      );
      final e = await failure(() => client.orders());
      expect(e.statusCode, 500);
      expect(e.code, 'internal_error');
    });

    test(
      'error sin formato conocido: código por estado y mensaje genérico',
      () async {
        final client = clientFor(
          (_) => http.Response('<html>Bad gateway</html>', 502),
        );
        final e = await failure(() => client.orders());
        expect(e.statusCode, 502);
        expect(e.code, 'unknown');
        expect(e.message, isNotEmpty);

        final c401 = clientFor((_) => http.Response('', 401));
        final e401 = await failure(() => c401.me());
        expect(e401.code, 'unauthorized');
      },
    );

    test('409 con orden ilegible no oculta el error', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {'code': 'invalid_state', 'message': 'Estado inválido.'},
          'order': {'id': 'x'},
        }, 409),
      );
      final e = await failure(() => client.review(id));
      expect(e.code, 'invalid_state');
      expect(e.order, isNull);
    });
  });

  group('fallos de red y respuestas rotas', () {
    test('SocketException', () async {
      final client = ApiClient(
        baseUrl: base,
        token: 't',
        httpClient: MockClient(
          (_) async => throw const SocketException('sin ruta'),
        ),
      );
      final e = await failure(() => client.me());
      expect(e.statusCode, 0);
      expect(e.code, 'network_error');
      expect(e.message, contains('conectar'));
    });

    test('ClientException', () async {
      final client = ApiClient(
        baseUrl: base,
        token: 't',
        httpClient: MockClient(
          (_) async => throw http.ClientException('caído'),
        ),
      );
      final e = await failure(() => client.orders());
      expect(e.code, 'network_error');
      expect(e.statusCode, 0);
    });

    test('timeout', () async {
      final client = ApiClient(
        baseUrl: base,
        token: 't',
        httpClient: MockClient((_) async => throw TimeoutException('lento')),
      );
      final e = await failure(() => client.orders());
      expect(e.code, 'network_error');
      expect(e.statusCode, 0);
    });

    testWidgets('sin respuesta tras 15 s se convierte en network_error', (
      tester,
    ) async {
      final client = ApiClient(
        baseUrl: base,
        token: 't',
        httpClient: MockClient((_) => Completer<http.Response>().future),
      );
      ApiException? error;
      client.me().then<void>(
        (_) {},
        onError: (Object e) {
          error = e as ApiException;
        },
      );
      await tester.pump(const Duration(seconds: 14));
      expect(error, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(error?.code, 'network_error');
      expect(error?.statusCode, 0);
    });

    test('JSON roto en respuesta 200', () async {
      final client = clientFor((_) => http.Response('{no es json', 200));
      final e = await failure(() => client.me());
      expect(e.code, 'unknown');
      expect(e.message, isNotEmpty);
    });

    test('200 con cuerpo de otra forma', () async {
      final client = clientFor((_) => jsonResponse([1, 2, 3], 200));
      final e = await failure(() => client.me());
      expect(e.code, 'unknown');
    });

    test('200 sin items en lista', () async {
      final client = clientFor((_) => jsonResponse({'otro': []}, 200));
      final e = await failure(() => client.orders());
      expect(e.code, 'unknown');
    });

    test('200 con campo obligatorio ausente', () async {
      final client = clientFor((_) => jsonResponse({'id': id}, 200));
      final e = await failure(() => client.order(id));
      expect(e.code, 'unknown');
    });

    test('200 con cuerpo vacío', () async {
      final client = clientFor((_) => http.Response('', 200));
      final e = await failure(() => client.me());
      expect(e.code, 'unknown');
    });
  });

  group('proveedores y asesor (contrato de la ola)', () {
    const sid = '33333333-3333-4333-8333-333333333301';
    const cid = '44444444-4444-4444-8444-444444444401';

    Map<String, dynamic> changeJson({String status = 'pending'}) => {
      'id': cid,
      'previousDestination': '0xAAA',
      'newDestination': '0xBBB',
      'reason': 'Cambio de banco',
      'status': status,
      'decisionReason': null,
      'createdAt': '2026-12-09T22:40:40Z',
      'decidedAt': null,
    };
    Map<String, dynamic> detailJson({
      String status = 'verified',
      Object? pending,
      List<Object> changes = const [],
    }) => {
      'id': sid,
      'name': 'Proveedor Demo',
      'network': 'EVM',
      'asset': 'USDC (prueba)',
      'registeredDestination': '0xAAA',
      'status': status,
      'createdAt': '2026-12-09T22:40:40Z',
      'pendingChange': pending,
      'events': [
        {
          'id': 'e1',
          'type': 'supplier_created',
          'reason': null,
          'changeId': null,
          'createdAt': '2026-12-09T22:40:40Z',
        },
      ],
      'destinationChanges': changes,
    };
    Map<String, dynamic> decisionJson(int blocked) => {
      'supplier': detailJson(),
      'blockedOrders': blocked,
    };
    const replyJson = {
      'action': 'answer',
      'text': 'Texto',
      'semaphore': null,
      'kind': 'unknown',
      'warnings': [],
    };

    final cases =
        <String, (String, String, Future<Object?> Function(ApiClient), Object)>{
          'supplier': (
            'GET',
            '/api/suppliers/$sid',
            (c) => c.supplier(sid),
            detailJson(),
          ),
          'createSupplier': (
            'POST',
            '/api/suppliers',
            (c) => c.createSupplier(
              name: 'N',
              network: 'EVM',
              asset: 'USDC',
              registeredDestination: '0xAAA',
            ),
            detailJson(status: 'pending_verification'),
          ),
          'verifySupplier': (
            'POST',
            '/api/suppliers/$sid/verify',
            (c) => c.verifySupplier(sid),
            detailJson(),
          ),
          'rejectSupplier': (
            'POST',
            '/api/suppliers/$sid/reject',
            (c) => c.rejectSupplier(sid, 'motivo'),
            detailJson(status: 'rejected'),
          ),
          'requestDestinationChange': (
            'POST',
            '/api/suppliers/$sid/destination-changes',
            (c) => c.requestDestinationChange(
              sid,
              newDestination: '0xBBB',
              reason: 'r',
            ),
            detailJson(pending: changeJson()),
          ),
          'approveDestinationChange': (
            'POST',
            '/api/suppliers/$sid/destination-changes/$cid/approve',
            (c) => c.approveDestinationChange(sid, cid),
            decisionJson(1),
          ),
          'rejectDestinationChange': (
            'POST',
            '/api/suppliers/$sid/destination-changes/$cid/reject',
            (c) => c.rejectDestinationChange(sid, cid, 'no'),
            decisionJson(0),
          ),
          'advisorStatus': (
            'GET',
            '/api/advisor/status',
            (c) => c.advisorStatus(),
            {'status': 'connected', 'llm': true, 'label': 'Asesor conectado'},
          ),
          'advise': (
            'POST',
            '/api/advisor/messages',
            (c) => c.advise(messages: ['hola']),
            replyJson,
          ),
        };

    cases.forEach((name, spec) {
      test('$name: verbo, ruta y Bearer', () async {
        final cap = Captured();
        final client = clientFor(
          (_) => jsonResponse(
            spec.$4,
            name == 'createSupplier' || name == 'requestDestinationChange'
                ? 201
                : 200,
          ),
          cap,
        );
        await spec.$3(client);
        expect(cap.request.method, spec.$1);
        expect(cap.request.url.toString(), '$base${spec.$2}');
        expect(cap.request.headers['Authorization'], 'Bearer tok-123');
        expect(cap.request.headers['Accept'], 'application/json');
      });
    });

    test('suppliers parsea status y pendingChange de la lista', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'items': [
            {
              'id': 's1',
              'name': 'A',
              'network': 'EVM',
              'asset': 'USDC',
              'registeredDestination': '0xAAA',
              'status': 'verified',
              'createdAt': '2026-12-09T22:40:40Z',
              'pendingChange': changeJson(),
            },
            {
              'id': 's2',
              'name': 'B',
              'network': 'EVM',
              'asset': 'USDC',
              'registeredDestination': '0xCCC',
              'status': 'pending_verification',
              'createdAt': '2026-12-09T22:40:40Z',
              'pendingChange': null,
            },
          ],
        }, 200),
      );
      final list = await client.suppliers();
      expect(list[0].pendingChange?.id, cid);
      expect(list[1].isVerified, isFalse);
    });

    test('supplier parsea eventos y cambios de cuenta', () async {
      final client = clientFor(
        (_) => jsonResponse(
          detailJson(
            pending: changeJson(),
            changes: [
              changeJson(),
              changeJson(status: 'approved'),
            ],
          ),
          200,
        ),
      );
      final d = await client.supplier(sid);
      expect(d.events.single.type, 'supplier_created');
      expect(d.destinationChanges.map((c) => c.status), [
        'pending',
        'approved',
      ]);
      expect(d.supplier.pendingChange?.newDestination, '0xBBB');
    });

    test('createSupplier envía los cuatro campos', () async {
      final cap = Captured();
      final client = clientFor(
        (_) => jsonResponse(detailJson(status: 'pending_verification'), 201),
        cap,
      );
      final d = await client.createSupplier(
        name: 'Nuevo',
        network: 'EVM',
        asset: 'USDC',
        registeredDestination: '0xAAA',
      );
      expect(jsonDecode(cap.body), {
        'name': 'Nuevo',
        'network': 'EVM',
        'asset': 'USDC',
        'registeredDestination': '0xAAA',
      });
      expect(d.supplier.status, 'pending_verification');
    });

    test(
      'rejectSupplier envía reason; verifySupplier no envía cuerpo',
      () async {
        final cap = Captured();
        final client = clientFor(
          (_) => jsonResponse(detailJson(status: 'rejected'), 200),
          cap,
        );
        await client.rejectSupplier(sid, 'Datos falsos');
        expect(jsonDecode(cap.body), {'reason': 'Datos falsos'});
        await client.verifySupplier(sid);
        expect(cap.body, isEmpty);
      },
    );

    test('requestDestinationChange envía newDestination y reason', () async {
      final cap = Captured();
      final client = clientFor(
        (_) => jsonResponse(detailJson(pending: changeJson()), 201),
        cap,
      );
      await client.requestDestinationChange(
        sid,
        newDestination: '0xBBB',
        reason: 'Cambio de banco',
      );
      expect(jsonDecode(cap.body), {
        'newDestination': '0xBBB',
        'reason': 'Cambio de banco',
      });
    });

    test('approve devuelve blockedOrders; reject envía reason', () async {
      final cap = Captured();
      var n = 3;
      final client = clientFor((_) => jsonResponse(decisionJson(n), 200), cap);
      final a = await client.approveDestinationChange(sid, cid);
      expect(a.blockedOrders, 3);
      expect(cap.body, isEmpty);
      n = 0;
      final r = await client.rejectDestinationChange(sid, cid, 'No procede');
      expect(r.blockedOrders, 0);
      expect(jsonDecode(cap.body), {'reason': 'No procede'});
    });

    test('los identificadores se codifican en la ruta', () async {
      final cap = Captured();
      final client = clientFor((_) => jsonResponse(detailJson(), 200), cap);
      await client.supplier('a/b c');
      expect(cap.request.url.path, '/api/suppliers/a%2Fb%20c');
    });

    test('advisorStatus parsea connected y label', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'status': 'not_connected',
          'llm': false,
          'label': 'Asesor pendiente de conexión',
        }, 200),
      );
      final s = await client.advisorStatus();
      expect(s.connected, isFalse);
      expect(s.label, 'Asesor pendiente de conexión');
    });

    test('advise con textos, imagen y formulario', () async {
      final cap = Captured();
      final client = clientFor((_) => jsonResponse(replyJson, 200), cap);
      final r = await client.advise(
        messages: ['uno', 'dos'],
        image: const AdvisorImage(mediaType: 'image/png', dataBase64: 'QUJD'),
        form: AdvisorForm.collection(),
      );
      expect(jsonDecode(cap.body), {
        'messages': [
          {'text': 'uno'},
          {'text': 'dos'},
        ],
        'image': {'mediaType': 'image/png', 'dataBase64': 'QUJD'},
        'form': {'kind': 'cobranza'},
      });
      expect(r.semaphore, isNull);
      expect(r.needsClarification, isFalse);
    });

    test('advise solo con formulario no envía claves vacías', () async {
      final cap = Captured();
      final client = clientFor((_) => jsonResponse(replyJson, 200), cap);
      await client.advise(
        form: AdvisorForm.store(
          cashPrice: '7999.00',
          payment: '149.00',
          periodicity: 'semanal',
          numberOfPayments: 104,
        ),
      );
      final body = jsonDecode(cap.body) as Map<String, dynamic>;
      expect(body.containsKey('image'), isFalse);
      expect(body['messages'], isEmpty);
      expect((body['form'] as Map)['cashPrice'], '7999.00');
    });

    testWidgets('advise espera hasta 45 s; el resto se rinde a los 15 s', (
      tester,
    ) async {
      final never = Completer<http.Response>();
      final client = ApiClient(
        baseUrl: base,
        token: 't',
        httpClient: MockClient((_) => never.future),
      );
      ApiException? advisorError;
      ApiException? ordersError;
      final advising = client
          .advise(messages: ['x'])
          .then<void>(
            (_) {},
            onError: (Object e) => advisorError = e as ApiException,
          );
      final listing = client.orders().then<void>(
        (_) {},
        onError: (Object e) => ordersError = e as ApiException,
      );
      await tester.pump(const Duration(seconds: 16));
      await listing;
      expect(ordersError?.code, 'network_error');
      expect(advisorError, isNull);
      await tester.pump(const Duration(seconds: 30));
      await advising;
      expect(advisorError?.code, 'network_error');
    });

    test('409 invalid_state al verificar un proveedor ya resuelto', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'invalid_state',
            'message': 'La solicitud ya fue resuelta.',
          },
        }, 409),
      );
      final e = await failure(() => client.approveDestinationChange(sid, cid));
      expect(e.statusCode, 409);
      expect(e.code, 'invalid_state');
      expect(e.message, 'La solicitud ya fue resuelta.');
    });

    test('422 validation_failed con fields como lista', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'validation_failed',
            'message': 'Revisa los datos.',
            'fields': [
              {
                'field': 'name',
                'message': 'Ya existe un proveedor con ese nombre.',
              },
              {
                'field': 'registeredDestination',
                'message': 'Destino inválido.',
              },
            ],
          },
        }, 422),
      );
      final e = await failure(
        () => client.createSupplier(
          name: 'N',
          network: 'n',
          asset: 'a',
          registeredDestination: 'x',
        ),
      );
      expect(e.code, 'validation_failed');
      expect(e.fields['name'], 'Ya existe un proveedor con ese nombre.');
      expect(e.fields['registeredDestination'], 'Destino inválido.');
    });

    test('503 advisor_not_connected conserva el código del servidor', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {
            'code': 'advisor_not_connected',
            'message': 'Asesor pendiente de conexión',
          },
        }, 503),
      );
      final e = await failure(() => client.advise(messages: ['hola']));
      expect(e.statusCode, 503);
      expect(e.code, 'advisor_not_connected');
      expect(e.message, 'Asesor pendiente de conexión');
    });

    test('un SupplierDetail ilegible sale como ApiException', () async {
      final client = clientFor((_) => jsonResponse({'id': 's'}, 200));
      final e = await failure(() => client.supplier(sid));
      expect(e.code, 'unknown');
    });
  });

  group('fixtures reales', () {
    bool missing(List<String> names) =>
        names.any((n) => !File('test/fixtures/$n').existsSync());

    test('lectura: me, integration, suppliers, orders, detalles', () async {
      const names = [
        'me_owner.json',
        'integration.json',
        'suppliers.json',
        'orders_list.json',
        'order_detail_a.json',
      ];
      if (missing(names)) {
        markTestSkipped('sin fixtures');
        return;
      }
      final client = clientFor((req) {
        final file = switch (req.url.path) {
          '/api/me' => 'me_owner.json',
          '/api/integration/tangem' => 'integration.json',
          '/api/suppliers' => 'suppliers.json',
          '/api/orders' => 'orders_list.json',
          _ => 'order_detail_a.json',
        };
        return http.Response(
          fixtureText(file),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      expect((await client.me()).role, 'owner');
      expect((await client.integration()).network, isNotEmpty);
      expect(await client.suppliers(), isNotEmpty);
      expect(await client.orders(), isNotEmpty);
      expect((await client.order(id)).events, isNotEmpty);
    });

    test('escritura: crear, rechazar, revisar', () async {
      const names = [
        'created_order.json',
        'rejected_order.json',
        'review_confirmed.json',
      ];
      if (missing(names)) {
        markTestSkipped('sin fixtures');
        return;
      }
      final client = clientFor((req) {
        final file = switch (req.url.path) {
          '/api/orders' => 'created_order.json',
          final p when p.endsWith('/reject') => 'rejected_order.json',
          _ => 'review_confirmed.json',
        };
        final status = file == 'created_order.json' ? 201 : 200;
        return http.Response(
          fixtureText(file),
          status,
          headers: {'content-type': 'application/json'},
        );
      });
      final created = await client.createOrder(
        supplierId: 's',
        amount: '1',
        requestedDestination: 'x',
      );
      expect(created.status, isNotEmpty);
      expect((await client.reject(id, 'x')).status, 'rejected');
      expect((await client.review(id)).outcome, 'confirmed');
    });

    for (final entry in {
      'error_401.json': (401, 'unauthorized'),
      'error_403.json': (403, 'forbidden'),
      'error_409_blocked.json': (409, 'invalid_state'),
      'error_422.json': (422, 'validation_failed'),
    }.entries) {
      test('error ${entry.key}', () async {
        if (missing([entry.key])) {
          markTestSkipped('sin fixtures');
          return;
        }
        final client = clientFor(
          (_) => http.Response(
            fixtureText(entry.key),
            entry.value.$1,
            headers: {'content-type': 'application/json'},
          ),
        );
        final e = await failure(() => client.review(id));
        expect(e.statusCode, entry.value.$1);
        expect(e.code, entry.value.$2);
        expect(e.message, isNotEmpty);
        if (entry.value.$1 == 409) expect(e.order, isNotNull);
        if (entry.value.$1 == 422) expect(e.fields, isNotEmpty);
      });
    }
  });

  group('autenticación (login y registro)', () {
    final sessionBody = {
      'token': 'bvs_abc123',
      'expiresAt': '2099-12-10T05:30:00Z',
      'user': {
        'id': 'u1',
        'email': 'ana@empresa.mx',
        'displayName': 'Ana Pérez',
        'role': 'accountant',
        'createdAt': '2026-12-09T05:30:00Z',
      },
    };

    ApiClient noToken(
      http.Response Function(http.Request) handler, [
      Captured? cap,
    ]) => ApiClient(
      baseUrl: base,
      token: '',
      httpClient: MockClient((req) async {
        if (cap != null) {
          cap.request = req;
          cap.body = req.body;
        }
        return handler(req);
      }),
    );

    test('register: POST /api/auth/register sin inviteCode si no viene', () async {
      final cap = Captured();
      final client = noToken((_) => jsonResponse(sessionBody, 201), cap);
      final s = await client.register(
        email: 'ana@empresa.mx',
        password: 'Clave-segura-2026',
        displayName: 'Ana Pérez',
        role: 'accountant',
      );
      expect(cap.request.method, 'POST');
      expect(cap.request.url.toString(), '$base/api/auth/register');
      expect(jsonDecode(cap.body), {
        'email': 'ana@empresa.mx',
        'password': 'Clave-segura-2026',
        'displayName': 'Ana Pérez',
        'role': 'accountant',
      });
      expect(s.token, 'bvs_abc123');
      expect(s.user.displayName, 'Ana Pérez');
      expect(s.expiresAt, DateTime.utc(2099, 12, 10, 5, 30));
    });

    test('register: inviteCode viaja solo si viene y no está vacío', () async {
      final cap = Captured();
      final client = noToken((_) => jsonResponse(sessionBody, 201), cap);
      await client.register(
        email: 'o@empresa.mx',
        password: 'Clave-segura-2026',
        displayName: 'Dueño',
        role: 'owner',
        inviteCode: 'codigo-de-prueba',
      );
      expect(
        (jsonDecode(cap.body) as Map)['inviteCode'],
        'codigo-de-prueba',
      );
      await client.register(
        email: 'o@empresa.mx',
        password: 'Clave-segura-2026',
        displayName: 'Dueño',
        role: 'owner',
        inviteCode: '',
      );
      expect((jsonDecode(cap.body) as Map).containsKey('inviteCode'), isFalse);
    });

    test('login: POST /api/auth/login con correo y contraseña', () async {
      final cap = Captured();
      final client = noToken((_) => jsonResponse(sessionBody, 200), cap);
      final s = await client.login(
        email: 'ana@empresa.mx',
        password: 'Clave-segura-2026',
      );
      expect(cap.request.method, 'POST');
      expect(cap.request.url.toString(), '$base/api/auth/login');
      expect(jsonDecode(cap.body), {
        'email': 'ana@empresa.mx',
        'password': 'Clave-segura-2026',
      });
      expect(s.user.role, 'accountant');
    });

    test('no envía Authorization cuando el token está vacío', () async {
      final cap = Captured();
      final client = noToken((_) => jsonResponse(sessionBody, 200), cap);
      await client.login(email: 'a@b.mx', password: 'Clave-segura-2026');
      expect(cap.request.headers.containsKey('Authorization'), isFalse);
      expect(cap.request.headers['Accept'], 'application/json');
    });

    test('sí envía Authorization cuando hay token', () async {
      final cap = Captured();
      final client = clientFor((_) => jsonResponse(sessionBody, 200), cap);
      await client.login(email: 'a@b.mx', password: 'Clave-segura-2026');
      expect(cap.request.headers['Authorization'], 'Bearer tok-123');
    });

    test('logout: POST /api/auth/logout con el token y 204 sin cuerpo', () async {
      final cap = Captured();
      final client = clientFor((_) => http.Response('', 204), cap);
      await client.logout();
      expect(cap.request.method, 'POST');
      expect(cap.request.url.toString(), '$base/api/auth/logout');
      expect(cap.request.headers['Authorization'], 'Bearer tok-123');
    });

    test('logout: 401 se informa como ApiException', () async {
      final client = clientFor(
        (_) => jsonResponse({
          'error': {'code': 'unauthorized', 'message': 'Falta el token.'},
        }, 401),
      );
      final e = await failure(() => client.logout());
      expect(e.statusCode, 401);
      expect(e.code, 'unauthorized');
    });

    test('login 401: mensaje del servidor', () async {
      final client = noToken(
        (_) => jsonResponse({
          'error': {
            'code': 'unauthorized',
            'message': 'Correo o contraseña incorrectos.',
          },
        }, 401),
      );
      final e = await failure(
        () => client.login(email: 'a@b.mx', password: 'Clave-segura-2026'),
      );
      expect(e.statusCode, 401);
      expect(e.code, 'unauthorized');
      expect(e.message, 'Correo o contraseña incorrectos.');
    });

    test('register 403: código de invitación inválido', () async {
      final client = noToken(
        (_) => jsonResponse({
          'error': {
            'code': 'forbidden',
            'message': 'El código de invitación no es válido.',
          },
        }, 403),
      );
      final e = await failure(
        () => client.register(
          email: 'o@empresa.mx',
          password: 'Clave-segura-2026',
          displayName: 'Dueño',
          role: 'owner',
          inviteCode: 'mal',
        ),
      );
      expect(e.statusCode, 403);
      expect(e.code, 'forbidden');
      expect(e.message, 'El código de invitación no es válido.');
    });

    test('register 422: fields como lista campo/mensaje', () async {
      final client = noToken(
        (_) => jsonResponse({
          'error': {
            'code': 'validation_failed',
            'message': 'Hay datos inválidos.',
            'fields': [
              {'field': 'email', 'message': 'Ya existe una cuenta con ese correo.'},
              {
                'field': 'password',
                'message': 'La contraseña debe incluir letras y números.',
              },
            ],
          },
        }, 422),
      );
      final e = await failure(
        () => client.register(
          email: 'a@b.mx',
          password: 'x',
          displayName: 'A',
          role: 'accountant',
        ),
      );
      expect(e.statusCode, 422);
      expect(e.code, 'validation_failed');
      expect(e.fields['email'], 'Ya existe una cuenta con ese correo.');
      expect(e.fields['password'], contains('letras y números'));
    });

    test('login 429: too_many_attempts', () async {
      final client = noToken(
        (_) => http.Response(
          jsonEncode({
            'error': {
              'code': 'too_many_attempts',
              'message': 'Demasiados intentos. Intenta de nuevo en unos minutos.',
            },
          }),
          429,
          headers: {'content-type': 'application/json', 'retry-after': '900'},
        ),
      );
      final e = await failure(
        () => client.login(email: 'a@b.mx', password: 'Clave-segura-2026'),
      );
      expect(e.statusCode, 429);
      expect(e.code, 'too_many_attempts');
      expect(e.message, contains('Demasiados intentos'));
    });

    test('429 sin cuerpo legible igual se clasifica como too_many_attempts',
        () async {
      final client = noToken((_) => http.Response('', 429));
      final e = await failure(
        () => client.login(email: 'a@b.mx', password: 'Clave-segura-2026'),
      );
      expect(e.code, 'too_many_attempts');
    });

    test('respuesta 200 ilegible en login es ApiException unknown', () async {
      final client = noToken((_) => jsonResponse({'token': 'x'}, 200));
      final e = await failure(
        () => client.login(email: 'a@b.mx', password: 'Clave-segura-2026'),
      );
      expect(e.code, 'unknown');
    });

    test('error de red en login es network_error', () async {
      final client = ApiClient(
        baseUrl: base,
        token: '',
        httpClient: MockClient((_) async => throw const SocketException('x')),
      );
      final e = await failure(
        () => client.login(email: 'a@b.mx', password: 'Clave-segura-2026'),
      );
      expect(e.code, 'network_error');
    });

    test('la contraseña no aparece en el texto de las excepciones', () async {
      final client = noToken((_) => http.Response('no es json', 500));
      final e = await failure(
        () => client.login(email: 'a@b.mx', password: 'Clave-segura-2026'),
      );
      expect('$e ${e.message}', isNot(contains('Clave-segura-2026')));
    });

    test('me() con user lo expone; sin user queda nulo', () async {
      final withUser = noToken(
        (_) => jsonResponse({
          'role': 'accountant',
          'permissions': {
            'createOrder': true,
            'rejectOrder': false,
            'requestReview': false,
          },
          'user': sessionBody['user'],
        }, 200),
      );
      expect((await withUser.me()).user!.email, 'ana@empresa.mx');
      final demo = noToken(
        (_) => jsonResponse({
          'role': 'owner',
          'permissions': {
            'createOrder': false,
            'rejectOrder': true,
            'requestReview': true,
          },
          'user': null,
        }, 200),
      );
      expect((await demo.me()).user, isNull);
    });
  });
}
