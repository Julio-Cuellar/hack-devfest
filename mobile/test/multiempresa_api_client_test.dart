import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _base = 'http://localhost:8080';

Object fx(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync()) as Object;

http.Response _json(Object body, int status) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _Cap {
  late http.Request request;
  Object? get body =>
      request.body.isEmpty ? null : jsonDecode(request.body) as Object;
}

ApiClient _client(
  http.Response Function(http.Request) handler, {
  _Cap? cap,
  String token = 'tok-123',
}) => ApiClient(
  baseUrl: _base,
  token: token,
  httpClient: MockClient((req) async {
    cap?.request = req;
    return handler(req);
  }),
);

Future<ApiException> _failure(Future<Object?> Function() f) async {
  try {
    await f();
  } on ApiException catch (e) {
    return e;
  }
  fail('Se esperaba una ApiException');
}

void main() {
  group('register con código de invitación', () {
    Future<Map<String, dynamic>> sent({
      String? inviteCode,
      String? role,
    }) async {
      final cap = _Cap();
      final c = _client(
        (_) => _json(fx('mt_auth_session_accountant.json'), 201),
        cap: cap,
        token: '',
      );
      await c.register(
        email: 'ana@empresa.mx',
        password: 'Clave-segura-2026',
        displayName: 'Ana Pérez',
        role: role,
        inviteCode: inviteCode,
      );
      return Map<String, dynamic>.from(cap.body! as Map);
    }

    test('sin código: el cuerpo no trae inviteCode ni role', () async {
      final body = await sent();
      expect(body.keys, unorderedEquals(['email', 'password', 'displayName']));
    });

    test('código vacío o solo espacios no viaja', () async {
      expect((await sent(inviteCode: '')).containsKey('inviteCode'), isFalse);
      expect(
        (await sent(inviteCode: '   ')).containsKey('inviteCode'),
        isFalse,
      );
    });

    test('con código: viaja recortado', () async {
      final body = await sent(inviteCode: '  CODIGO-DE-PRUEBA-0001 ');
      expect(body['inviteCode'], 'CODIGO-DE-PRUEBA-0001');
    });

    test('role sigue viajando si se da', () async {
      expect((await sent(role: 'owner'))['role'], 'owner');
    });

    test('la respuesta trae organización y permisos', () async {
      final c = _client(
        (_) => _json(fx('mt_auth_session_accountant.json'), 201),
        token: '',
      );
      final s = await c.register(
        email: 'ana@empresa.mx',
        password: 'Clave-segura-2026',
        displayName: 'Ana Pérez',
        inviteCode: 'X',
      );
      expect(s.organization?.name, 'Dueña Demo');
      expect(s.grants, {'suppliers.read', 'orders.read'});
    });

    test('422 en inviteCode llega en fields sin eco del código', () async {
      final c = _client(
        (_) => _json({
          'error': {
            'code': 'validation_failed',
            'message': 'Hay datos inválidos.',
            'fields': [
              {
                'field': 'inviteCode',
                'message': 'El código de invitación no es válido.',
              },
            ],
          },
        }, 422),
        token: '',
      );
      final e = await _failure(
        () => c.register(
          email: 'ana@empresa.mx',
          password: 'Clave-segura-2026',
          displayName: 'Ana',
          inviteCode: 'SECRETO-NO-DEBE-SALIR',
        ),
      );
      expect(e.fields['inviteCode'], 'El código de invitación no es válido.');
      expect(e.toString(), isNot(contains('SECRETO')));
      expect(e.message, isNot(contains('SECRETO')));
    });
  });

  group('equipo', () {
    test('team: GET /api/team con el token', () async {
      final cap = _Cap();
      final c = _client((_) => _json(fx('mt_team.json'), 200), cap: cap);
      final t = await c.team();
      expect(cap.request.method, 'GET');
      expect(cap.request.url.toString(), '$_base/api/team');
      expect(cap.request.headers['Authorization'], 'Bearer tok-123');
      expect(t.members, hasLength(2));
      expect(t.invitations.first.email, 'luis@empresa.mx');
    });

    test(
      'createInvitation: POST con correo y permisos; devuelve el código',
      () async {
        final cap = _Cap();
        final c = _client(
          (_) => _json(fx('mt_invitation_created.json'), 201),
          cap: cap,
        );
        final i = await c.createInvitation('nuevo@empresa.mx', [
          'suppliers.read',
          'orders.read',
        ]);
        expect(cap.request.method, 'POST');
        expect(cap.request.url.toString(), '$_base/api/team/invitations');
        expect(cap.body, {
          'email': 'nuevo@empresa.mx',
          'permissions': ['suppliers.read', 'orders.read'],
        });
        expect(i.code, 'CODIGO-DE-PRUEBA-0001');
        expect(i.id, 'inv-3');
      },
    );

    test('createInvitation 422: permisos desconocidos en fields', () async {
      final c = _client(
        (_) => _json({
          'error': {
            'code': 'validation_failed',
            'message': 'Hay datos inválidos.',
            'fields': [
              {'field': 'permissions', 'message': 'Permiso desconocido.'},
            ],
          },
        }, 422),
      );
      final e = await _failure(() => c.createInvitation('a@empresa.mx', ['x']));
      expect(e.statusCode, 422);
      expect(e.fields['permissions'], 'Permiso desconocido.');
    });

    test('updateMemberPermissions: PUT al miembro, id codificado', () async {
      final cap = _Cap();
      final c = _client((_) => _json(fx('mt_member.json'), 200), cap: cap);
      final m = await c.updateMemberPermissions('u acct/1', [
        'orders.read',
        'orders.create',
      ]);
      expect(cap.request.method, 'PUT');
      expect(
        cap.request.url.toString(),
        '$_base/api/team/members/u%20acct%2F1/permissions',
      );
      expect(cap.body, {
        'permissions': ['orders.read', 'orders.create'],
      });
      expect(m.permissions, {'orders.read', 'orders.create'});
    });

    test('removeMember: DELETE y 204 sin cuerpo', () async {
      final cap = _Cap();
      final c = _client((_) => http.Response('', 204), cap: cap);
      await c.removeMember('u-acct');
      expect(cap.request.method, 'DELETE');
      expect(cap.request.url.toString(), '$_base/api/team/members/u-acct');
      expect(cap.request.headers['Authorization'], 'Bearer tok-123');
    });

    test('revokeInvitation: DELETE y 204 sin cuerpo', () async {
      final cap = _Cap();
      final c = _client((_) => http.Response('', 204), cap: cap);
      await c.revokeInvitation('inv-1');
      expect(cap.request.method, 'DELETE');
      expect(cap.request.url.toString(), '$_base/api/team/invitations/inv-1');
    });

    test('403 de un contador y 404 de otra organización se informan', () async {
      final c403 = _client(
        (_) => _json({
          'error': {
            'code': 'forbidden',
            'message': 'No tienes permiso para esta acción.',
          },
        }, 403),
      );
      final e = await _failure(() => c403.team());
      expect(e.statusCode, 403);
      expect(e.code, 'forbidden');
      expect(e.message, 'No tienes permiso para esta acción.');

      final c404 = _client(
        (_) => _json({
          'error': {'code': 'not_found', 'message': 'No encontrado.'},
        }, 404),
      );
      final e404 = await _failure(() => c404.removeMember('ajeno'));
      expect(e404.statusCode, 404);
      expect(e404.code, 'not_found');
    });

    test('409 al quitar al dueño llega como invalid_state', () async {
      final c = _client(
        (_) => _json({
          'error': {
            'code': 'invalid_state',
            'message': 'No se puede quitar al dueño.',
          },
        }, 409),
      );
      final e = await _failure(() => c.removeMember('u-owner'));
      expect(e.statusCode, 409);
      expect(e.code, 'invalid_state');
    });

    test('un 401 avisa al cliente de sesión vencida', () async {
      var avisos = 0;
      final c = ApiClient(
        baseUrl: _base,
        token: 'tok',
        onUnauthorized: () => avisos++,
        httpClient: MockClient(
          (_) async => _json({
            'error': {'code': 'unauthorized', 'message': 'Sesión vencida.'},
          }, 401),
        ),
      );
      await _failure(() => c.team());
      expect(avisos, 1);
    });

    test(
      'team con cuerpo ilegible da error legible, no una excepción cruda',
      () async {
        final c = _client((_) => _json(['no', 'es', 'objeto'], 200));
        final e = await _failure(() => c.team());
        expect(e.code, 'unknown');
      },
    );
  });

  group('me', () {
    test('GET /api/me con organizationId y grants', () async {
      final c = _client((_) => _json(fx('mt_me_accountant.json'), 200));
      final s = await c.me();
      expect(s.organizationId, '11111111-aaaa-bbbb-cccc-000000000001');
      expect(s.grants, {'suppliers.read', 'orders.read'});
    });
  });
}
