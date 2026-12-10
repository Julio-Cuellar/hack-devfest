import 'dart:convert';
import 'dart:io';

import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> fx(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  group('Grants', () {
    test('los seis permisos del contrato, en orden', () {
      expect(Grants.all, [
        'suppliers.read',
        'suppliers.create',
        'orders.read',
        'orders.create',
        'changes.request',
        'advisor.use',
      ]);
      expect(Grants.suppliersRead, 'suppliers.read');
      expect(Grants.advisorUse, 'advisor.use');
    });

    test('cada permiso tiene etiqueta y descripción en español', () {
      for (final g in Grants.all) {
        expect(Grants.label(g), isNot(g), reason: g);
        expect(Grants.description(g), isNotEmpty, reason: g);
      }
    });

    test('un permiso desconocido se muestra tal cual', () {
      expect(Grants.label('otra.cosa'), 'otra.cosa');
      expect(Grants.description('otra.cosa'), '');
    });
  });

  group('AuthSession multiempresa', () {
    test('lee organization y grants de la respuesta de login', () {
      final s = AuthSession.fromJson(fx('mt_auth_session_accountant.json'));
      expect(s.organization?.id, '11111111-aaaa-bbbb-cccc-000000000001');
      expect(s.organization?.name, 'Dueña Demo');
      expect(s.grants, {'suppliers.read', 'orders.read'});
      expect(s.user.role, 'accountant');
    });

    test('grants ausente significa conjunto vacío', () {
      final json = fx('mt_auth_session_accountant.json')..remove('grants');
      final s = AuthSession.fromJson(json);
      expect(s.grants, isEmpty);
    });

    test('organization ausente es tolerado (nula)', () {
      final json = fx('mt_auth_session_owner.json')..remove('organization');
      final s = AuthSession.fromJson(json);
      expect(s.organization, isNull);
    });

    test('ignora entradas de grants que no son texto', () {
      final json = fx('mt_auth_session_owner.json')
        ..['grants'] = ['orders.read', 3, null];
      expect(AuthSession.fromJson(json).grants, {'orders.read'});
    });

    test('copyWith cambia grants y organización sin tocar el token', () {
      final s = AuthSession.fromJson(fx('mt_auth_session_accountant.json'));
      final c = s.copyWith(
        grants: {'advisor.use'},
        organization: const Organization(id: 'o2', name: 'Otra'),
      );
      expect(c.grants, {'advisor.use'});
      expect(c.organization?.id, 'o2');
      expect(c.token, s.token);
      expect(c.user.id, s.user.id);
    });

    test('toJson y fromJson son inversos (persistencia)', () {
      final s = AuthSession.fromJson(fx('mt_auth_session_accountant.json'));
      final back = AuthSession.fromJson(s.toJson());
      expect(back.token, s.token);
      expect(back.grants, s.grants);
      expect(back.organization?.name, 'Dueña Demo');
      expect(back.expiresAt, s.expiresAt);
    });

    test('toString no revela el token ni los permisos', () {
      final s = AuthSession.fromJson(fx('mt_auth_session_owner.json'));
      expect(s.toString(), isNot(contains('jwt-sintetico')));
    });
  });

  group('Session (GET /api/me) multiempresa', () {
    test('lee organizationId y grants', () {
      final s = Session.fromJson(fx('mt_me_accountant.json'));
      expect(s.organizationId, '11111111-aaaa-bbbb-cccc-000000000001');
      expect(s.grants, {'suppliers.read', 'orders.read'});
      expect(s.isOwner, isFalse);
    });

    test('contador: can solo con el permiso concedido', () {
      final s = Session.fromJson(fx('mt_me_accountant.json'));
      expect(s.can(Grants.ordersRead), isTrue);
      expect(s.can(Grants.ordersCreate), isFalse);
      expect(s.can(Grants.advisorUse), isFalse);
    });

    test('el dueño puede todo aunque grants venga vacío', () {
      final json = fx('mt_me_owner.json')..['grants'] = <String>[];
      final s = Session.fromJson(json);
      expect(s.isOwner, isTrue);
      for (final g in Grants.all) {
        expect(s.can(g), isTrue, reason: g);
      }
    });

    test('token demo (sin user ni grants) conserva todos los permisos', () {
      final s = Session.fromJson(fx('mt_me_demo.json'));
      expect(s.user, isNull);
      expect(s.grants, Grants.all.toSet());
      expect(s.can(Grants.ordersCreate), isTrue);
    });

    test('con usuario real, grants ausente significa vacío', () {
      final json = fx('mt_me_accountant.json')..remove('grants');
      final s = Session.fromJson(json);
      expect(s.grants, isEmpty);
      expect(s.can(Grants.ordersRead), isFalse);
    });

    test('un token demo con grants explícitos los respeta', () {
      final json = fx('mt_me_demo.json')..['grants'] = ['orders.read'];
      expect(Session.fromJson(json).grants, {'orders.read'});
    });

    test('las respuestas antiguas (me_owner.json) siguen leyéndose', () {
      final s = Session.fromJson(
        jsonDecode(File('test/fixtures/me_owner.json').readAsStringSync())
            as Map<String, dynamic>,
      );
      expect(s.role, 'owner');
      expect(s.organizationId, isNull);
      expect(s.can(Grants.suppliersRead), isTrue); // dueño, y demo sin user
    });

    test('el constructor no concede nada por omisión', () {
      const s = Session(
        role: 'accountant',
        permissions: Permissions(
          createOrder: true,
          rejectOrder: false,
          requestReview: false,
        ),
      );
      expect(s.grants, isEmpty);
      expect(s.can(Grants.ordersRead), isFalse);
    });
  });

  group('Equipo', () {
    test('TeamOverview lee miembros e invitaciones', () {
      final t = TeamOverview.fromJson(fx('mt_team.json'));
      expect(t.members, hasLength(2));
      expect(t.invitations, hasLength(2));
      final owner = t.members.first;
      expect(owner.role, 'owner');
      expect(owner.isOwner, isTrue);
      expect(owner.active, isTrue);
      expect(owner.createdAt, DateTime.utc(2026, 5, 1, 10));
      final ana = t.members.last;
      expect(ana.isOwner, isFalse);
      expect(ana.permissions, {'suppliers.read', 'orders.read'});
    });

    test('invitaciones con su estado y sin código', () {
      final t = TeamOverview.fromJson(fx('mt_team.json'));
      expect(t.invitations.map((i) => i.status), ['pending', 'expired']);
      expect(t.invitations.first.isPending, isTrue);
      expect(t.invitations.last.isPending, isFalse);
      expect(t.invitations.first.code, isNull);
      expect(t.invitations.first.expiresAt, DateTime.utc(2099, 5, 9, 9));
    });

    test('miembros e invitaciones ausentes son listas vacías', () {
      final t = TeamOverview.fromJson(<String, dynamic>{});
      expect(t.members, isEmpty);
      expect(t.invitations, isEmpty);
    });

    test('active ausente se considera activo; false, deshabilitado', () {
      final base = fx('mt_member.json');
      expect(TeamMember.fromJson(base..remove('active')).active, isTrue);
      expect(TeamMember.fromJson(base..['active'] = false).active, isFalse);
    });

    test('la invitación creada trae el código una vez y estado pendiente', () {
      final i = TeamInvitation.fromJson(fx('mt_invitation_created.json'));
      expect(i.code, 'CODIGO-DE-PRUEBA-0001');
      expect(i.status, 'pending');
      expect(i.permissions, {'suppliers.read', 'orders.read'});
    });

    test('toString de la invitación no revela el código', () {
      final i = TeamInvitation.fromJson(fx('mt_invitation_created.json'));
      expect(i.toString(), isNot(contains('CODIGO-DE-PRUEBA')));
    });

    test('un miembro sin id o correo es una respuesta ilegible', () {
      expect(
        () => TeamMember.fromJson(fx('mt_member.json')..remove('id')),
        throwsFormatException,
      );
    });
  });
}
