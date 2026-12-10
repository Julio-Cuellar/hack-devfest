// Comprobación de punta a punta del cliente Dart contra el backend real.
// Uso (desde mobile/): API_URL=http://localhost:8080 OWNER_TOKEN=... ACCOUNTANT_TOKEN=... dart run tool/e2e_check.dart
// Crea órdenes extra para review/reject: no toca las órdenes A y B de la semilla. Reinicia el backend después.
import 'dart:io';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/models.dart';

int _fallos = 0;

void _check(String nombre, bool ok, [String detalle = '']) {
  if (!ok) _fallos++;
  stdout.writeln('${ok ? 'OK   ' : 'FALLA'} $nombre${detalle.isEmpty ? '' : ' — $detalle'}');
}

Future<ApiException?> _espera(Future<Object?> Function() f) async {
  try {
    await f();
    return null;
  } on ApiException catch (e) {
    return e;
  }
}

Future<void> main() async {
  final env = Platform.environment;
  final url = env['API_URL'] ?? 'http://localhost:8080';
  final owner = ApiClient(baseUrl: url, token: env['OWNER_TOKEN'] ?? '');
  final acct = ApiClient(baseUrl: url, token: env['ACCOUNTANT_TOKEN'] ?? '');

  final me = await owner.me();
  _check('me dueño', me.role == 'owner' && me.permissions.requestReview);
  final meC = await acct.me();
  _check('me contador', meC.role == 'accountant' && meC.permissions.createOrder);
  final integ = await owner.integration();
  _check('integración', integ.label.isNotEmpty, integ.label);
  final sup = (await owner.suppliers()).first;

  final lista = await owner.orders();
  final a = lista.where((o) => o.status == 'blocked').toList();
  final b = lista.where((o) => o.status == 'pending').toList();
  _check('semilla: A bloqueada y B pendiente', a.length == 1 && b.length == 1, '${lista.length} órdenes');

  final detA = await owner.order(a.first.id);
  _check('A: destinos distintos, con historial', detA.destinationsDiffer && detA.events.isNotEmpty);
  final eA = await _espera(() => owner.review(a.first.id));
  _check('A: revisión da 409 invalid_state', eA?.statusCode == 409 && eA?.code == 'invalid_state',
      eA?.message ?? 'sin error');

  final e403 = await _espera(() => acct.review(b.first.id));
  _check('contador no puede revisar (403)', e403?.statusCode == 403);
  final e403b = await _espera(() => owner.createOrder(
      supplierId: sup.id, amount: '1.00', requestedDestination: sup.registeredDestination));
  _check('dueño no puede crear (403)', e403b?.statusCode == 403);

  final e422 = await _espera(() => acct.createOrder(supplierId: sup.id, amount: '', requestedDestination: ''));
  _check('422 con campos', e422?.statusCode == 422 && e422!.fields.isNotEmpty, e422?.fields.keys.join(',') ?? '');

  // Orden extra: doble revisión en paralelo -> un solo éxito y un 409.
  final extra = await acct.createOrder(
      supplierId: sup.id, amount: '100.00', requestedDestination: sup.registeredDestination);
  _check('crear orden coincidente => pending', extra.status == 'pending');
  final res = await Future.wait([
    owner.review(extra.id).then<Object>((r) => r).catchError((Object e) => e),
    owner.review(extra.id).then<Object>((r) => r).catchError((Object e) => e),
  ]);
  final oks = res.whereType<ReviewResult>().toList();
  final errs = res.whereType<ApiException>().toList();
  _check('doble revisión: un éxito y un 409', oks.length == 1 && errs.length == 1 && errs.first.statusCode == 409,
      'éxitos=${oks.length} errores=${errs.map((e) => e.statusCode).join(',')}');
  if (oks.isNotEmpty) {
    _check('resultado confirmed y order review_requested',
        oks.first.outcome == 'confirmed' && oks.first.order.status == 'review_requested',
        '${oks.first.outcome} · ${oks.first.integrationLabel}');
  }

  // Orden extra para rechazar.
  final rej = await acct.createOrder(
      supplierId: sup.id, amount: '50.00', requestedDestination: sup.registeredDestination);
  final r = await owner.reject(rej.id, 'Prueba de rechazo');
  _check('rechazo desde pending', r.status == 'rejected');
  final e409 = await _espera(() => owner.reject(rej.id, 'otra vez'));
  _check('rechazo fuera de pending da 409', e409?.statusCode == 409);

  // Orden bloqueada creada por la API.
  final reg = sup.registeredDestination;
  final alt = '${reg.substring(0, reg.length - 1)}0';
  final blk = await acct.createOrder(supplierId: sup.id, amount: '10.00', requestedDestination: alt);
  _check('destino alterado => blocked', blk.status == 'blocked');

  // --- Proveedores: alta y verificación ---
  final marca = DateTime.now().millisecondsSinceEpoch.toRadixString(16).toUpperCase();
  final dest0 = '0x7A${marca.padLeft(38, '0')}';
  final nuevoDet = await acct.createSupplier(
      name: 'Proveedor E2E $marca',
      network: 'EVM · red de prueba (por confirmar)',
      asset: 'USDC (prueba)',
      registeredDestination: dest0);
  final nuevo = nuevoDet.supplier;
  _check('alta: queda pendiente de verificación', nuevo.status == 'pending_verification' && !nuevo.isVerified);
  final eNoVer = await _espera(() => acct.createOrder(
      supplierId: nuevo.id, amount: '5.00', requestedDestination: dest0));
  _check('orden con proveedor sin verificar da 422 en supplierId',
      eNoVer?.statusCode == 422 && eNoVer!.fields.containsKey('supplierId'), eNoVer?.message ?? 'sin error');
  final eVer403 = await _espera(() => acct.verifySupplier(nuevo.id));
  _check('contador no puede verificar (403)', eVer403?.statusCode == 403);
  final ver = (await owner.verifySupplier(nuevo.id)).supplier;
  _check('dueño verifica', ver.status == 'verified' && ver.isVerified);
  final detNuevo = await owner.supplier(nuevo.id);
  _check('historial: alta y verificación',
      detNuevo.events.map((e) => e.type).toList().join(',') == 'supplier_created,supplier_verified',
      detNuevo.events.map((e) => e.type).join(','));

  // --- Cambio de cuenta: solicitud, aprobación y bloqueo condicional ---
  final destNueva = '0x7A${'${marca}B'.padLeft(38, '0')}';
  final ordCoincide = await acct.createOrder(supplierId: nuevo.id, amount: '7.00', requestedDestination: dest0);
  _check('orden previa pending', ordCoincide.status == 'pending');
  final sol = await acct.requestDestinationChange(nuevo.id, newDestination: destNueva, reason: 'Cambio de banco');
  _check('solicitud de cambio queda pendiente', sol.supplier.pendingChange != null);
  final eDup = await _espera(() => acct.requestDestinationChange(
      nuevo.id, newDestination: '0x7A${'${marca}C'.padLeft(38, '0')}', reason: 'otra'));
  _check('segunda solicitud da 409', eDup?.statusCode == 409, eDup?.message ?? 'sin error');
  final eApr403 = await _espera(() => acct.approveDestinationChange(nuevo.id, sol.supplier.pendingChange!.id));
  _check('contador no puede aprobar (403)', eApr403?.statusCode == 403);
  final apr = await owner.approveDestinationChange(nuevo.id, sol.supplier.pendingChange!.id);
  _check('aprobar cambia la cuenta y bloquea la orden con la cuenta anterior',
      apr.supplier.supplier.registeredDestination.toLowerCase() == destNueva.toLowerCase() && apr.blockedOrders == 1,
      'bloqueadas=${apr.blockedOrders}');
  final tras = await owner.order(ordCoincide.id);
  _check('la orden anterior quedó bloqueada', tras.status == 'blocked');
  final eRe = await _espera(() => owner.approveDestinationChange(nuevo.id, sol.supplier.pendingChange!.id));
  _check('aprobar dos veces da 409', eRe?.statusCode == 409);

  // --- Asesor ---
  final est = await acct.advisorStatus();
  _check('asesor conectado', est.connected && est.label.isNotEmpty, est.label);
  final cobr = await acct.advise(form: AdvisorForm.collection());
  _check('asesor: cobranza orienta sin semáforo', cobr.kind == 'cobranza' && cobr.text.isNotEmpty);
  final tienda = await acct.advise(
      form: AdvisorForm.store(
          cashPrice: '7999.00', payment: '149.00', periodicity: 'semanal', numberOfPayments: 104));
  _check('asesor: compra en abonos cara sale en rojo', tienda.action == 'answer' && tienda.semaphore == 'red');
  final prest = await acct.advise(
      form: AdvisorForm.loan(
          lenderName: 'Marca de Ejemplo',
          offeredAmount: '3000',
          depositedAmount: '2100',
          totalToPay: '3600',
          termDays: 7,
          asksAdvance: true,
          pressure: true));
  _check('asesor: préstamo con anticipo sale en rojo', prest.semaphore == 'red');
  final eAdv = await _espera(() => acct.advise());
  _check('asesor sin entrada da 422', eAdv?.statusCode == 422, eAdv?.message ?? 'sin error');

  // --- Login y registro ---
  final correo = 'e2e-${marca.toLowerCase()}@empresa.mx';
  const clave = 'Clave-segura-2026';
  final anon = ApiClient(baseUrl: url, token: '');
  final regSes = await anon.register(email: correo, password: clave, displayName: 'Usuaria E2E', role: 'accountant');
  _check('registro: token bvs_ y usuario contador',
      regSes.token.startsWith('bvs_') && regSes.user.role == 'accountant' && regSes.user.email == correo && !regSes.isExpired);
  final sesion = ApiClient(baseUrl: url, token: regSes.token);
  final meS = await sesion.me();
  _check('me con sesión trae el usuario', meS.role == 'accountant' && meS.user?.email == correo);
  _check('me con token demo no trae usuario', (await acct.me()).user == null);
  final eMail = await _espera(() => anon.register(
      email: correo.toUpperCase(), password: clave, displayName: 'Otra', role: 'accountant'));
  _check('correo repetido (otras mayúsculas) da 422 en email',
      eMail?.statusCode == 422 && eMail!.fields.containsKey('email'), eMail?.message ?? 'sin error');
  final eDebil = await _espera(() => anon.register(
      email: 'debil-${marca.toLowerCase()}@empresa.mx', password: 'corta', displayName: 'D', role: 'accountant'));
  _check('contraseña débil da 422 en password y displayName',
      eDebil?.statusCode == 422 && eDebil!.fields.containsKey('password') && eDebil.fields.containsKey('displayName'),
      eDebil?.fields.keys.join(',') ?? 'sin error');
  final eMal = await _espera(() => anon.login(email: correo, password: 'otra-clave-123'));
  _check('login con contraseña mala da 401', eMal?.statusCode == 401, eMal?.message ?? 'sin error');
  final lg = await anon.login(email: correo, password: clave);
  _check('login correcto: misma persona, sesión nueva', lg.user.id == regSes.user.id && lg.token != regSes.token);

  // Dueño: se registra como cualquier otra cuenta, sin código.
  final dueno = await anon.register(
      email: 'dueno-${marca.toLowerCase()}@empresa.mx', password: clave, displayName: 'Dueña E2E', role: 'owner');
  _check('dueño se registra sin código', dueno.user.role == 'owner' && dueno.token.startsWith('bvs_'));
  final sesDueno = ApiClient(baseUrl: url, token: dueno.token);
  final eAlta = await _espera(() => sesDueno.createSupplier(
      name: 'Prov sesion dueño $marca',
      network: 'EVM · red de prueba (por confirmar)',
      asset: 'USDC (prueba)',
      registeredDestination: '0x7A${'${marca}D'.padLeft(38, '0')}'));
  _check('sesión de dueño no puede dar de alta (403)', eAlta?.statusCode == 403);
  final altaOk = await _espera(() => sesion.createSupplier(
      name: 'Prov sesion contador $marca',
      network: 'EVM · red de prueba (por confirmar)',
      asset: 'USDC (prueba)',
      registeredDestination: '0x7A${'${marca}E'.padLeft(38, '0')}'));
  _check('sesión de contador sí puede dar de alta', altaOk == null, altaOk?.message ?? '');
  await sesDueno.logout();

  await sesion.logout();
  final eTras = await _espera(() => sesion.me());
  _check('tras cerrar sesión, el token da 401', eTras?.statusCode == 401);
  final eOtra = await _espera(() => ApiClient(baseUrl: url, token: lg.token).me());
  _check('otra sesión de la misma persona sigue válida', eOtra == null);

  // =====================================================================
  // requiere backend multiempresa
  // Bloque listo para activar al integrar el contrato multiempresa
  // (docs/integracion/contrato-multiempresa.md). Para activarlo:
  //   1. quita el prefijo «// » de las líneas de este bloque;
  //   2. en la sección «Login y registro» de arriba, los registros con
  //      role: 'accountant' y sin código dejan de ser válidos (dan 422 en
  //      inviteCode) y los tokens ya no empiezan con «bvs_» sino que son JWT:
  //      ajústalos o reemplázalos por este bloque.
  // Datos sintéticos; no imprime contraseñas, tokens ni códigos.
  // =====================================================================
  // final claveMt = 'Clave-segura-2026';
  // final dosPuntos = RegExp(r'^[^.]+\.[^.]+\.[^.]+$');
  // final anonMt = ApiClient(baseUrl: url, token: '');
  //
  // // Dueño de la empresa A: se registra sin rol ni código y crea su empresa.
  // final duenoA = await anonMt.register(
  //     email: 'mt-a-${marca.toLowerCase()}@empresa.mx', password: claveMt, displayName: 'Empresa Alfa $marca');
  // _check('mt: registro sin código crea un dueño con organización',
  //     duenoA.user.role == 'owner' && duenoA.organization != null && !duenoA.isExpired);
  // _check('mt: el token es un JWT (tres partes)', dosPuntos.hasMatch(duenoA.token));
  // _check('mt: el dueño recibe los seis permisos', duenoA.grants.length == 6, '${duenoA.grants.length} permisos');
  // final apiA = ApiClient(baseUrl: url, token: duenoA.token);
  // final meA = await apiA.me();
  // _check('mt: me trae organizationId y grants',
  //     meA.organizationId == duenoA.organization!.id && meA.grants.length == 6);
  //
  // // Contador sin invitación: no se puede.
  // final eSinCodigo = await _espera(() => anonMt.register(
  //     email: 'mt-sc-${marca.toLowerCase()}@empresa.mx', password: claveMt, displayName: 'Sin Codigo', role: 'accountant'));
  // _check('mt: contador sin código da 422 en inviteCode',
  //     eSinCodigo?.statusCode == 422 && eSinCodigo!.fields.containsKey('inviteCode'), eSinCodigo?.message ?? 'sin error');
  //
  // // Invitación con dos permisos de lectura.
  // final correoCt = 'mt-ct-${marca.toLowerCase()}@empresa.mx';
  // final inv = await apiA.createInvitation(correoCt, ['suppliers.read', 'orders.read']);
  // _check('mt: la invitación entrega el código una sola vez',
  //     (inv.code ?? '').isNotEmpty && inv.isPending && inv.permissions.length == 2);
  // final equipo1 = await apiA.team();
  // _check('mt: el listado del equipo no trae códigos y muestra la invitación pendiente',
  //     equipo1.invitations.any((i) => i.id == inv.id && i.isPending && i.code == null));
  //
  // // Código ajeno a otro correo, y luego el correcto.
  // final eOtroCorreo = await _espera(() => anonMt.register(
  //     email: 'mt-otro-${marca.toLowerCase()}@empresa.mx', password: claveMt, displayName: 'Otra Persona', inviteCode: inv.code));
  // _check('mt: el código con otro correo da 422 en inviteCode',
  //     eOtroCorreo?.statusCode == 422 && eOtroCorreo!.fields.containsKey('inviteCode'));
  // final ct = await anonMt.register(
  //     email: correoCt, password: claveMt, displayName: 'Contadora Alfa', inviteCode: inv.code);
  // _check('mt: con el código, el contador entra a la organización del dueño con los permisos invitados',
  //     ct.user.role == 'accountant' && ct.organization?.id == duenoA.organization!.id &&
  //         ct.grants.length == 2 && ct.grants.contains('orders.read'));
  // final eReuso = await _espera(() => anonMt.register(
  //     email: correoCt, password: claveMt, displayName: 'Contadora Alfa', inviteCode: inv.code));
  // _check('mt: el código es de un solo uso (422)', eReuso?.statusCode == 422);
  // final apiCt = ApiClient(baseUrl: url, token: ct.token);
  //
  // // Permisos por función.
  // _check('mt: el contador con suppliers.read lista proveedores', (await apiCt.suppliers()).isEmpty);
  // final eAltaSinPermiso = await _espera(() => apiCt.createSupplier(
  //     name: 'Prov Alfa $marca', network: 'EVM · red de prueba (por confirmar)', asset: 'USDC (prueba)',
  //     registeredDestination: '0x7A${'${marca}F'.padLeft(38, '0')}'));
  // _check('mt: sin suppliers.create el alta da 403', eAltaSinPermiso?.statusCode == 403, eAltaSinPermiso?.message ?? 'sin error');
  // final eEquipoCt = await _espera(() => apiCt.team());
  // _check('mt: el contador no ve el equipo (403)', eEquipoCt?.statusCode == 403);
  //
  // // El JWT anuncia, la base decide: el cambio aplica al instante con el mismo token.
  // await apiA.updateMemberPermissions(ct.user.id, ['suppliers.read', 'suppliers.create', 'orders.read']);
  // final altaTrasCambio = await _espera(() => apiCt.createSupplier(
  //     name: 'Prov Alfa $marca', network: 'EVM · red de prueba (por confirmar)', asset: 'USDC (prueba)',
  //     registeredDestination: '0x7A${'${marca}F'.padLeft(38, '0')}'));
  // _check('mt: tras dar suppliers.create, el mismo token ya puede dar de alta', altaTrasCambio == null, altaTrasCambio?.message ?? '');
  // final provA = (await apiCt.suppliers()).firstWhere((p) => p.name == 'Prov Alfa $marca');
  //
  // // Aislamiento entre organizaciones.
  // final duenoB = await anonMt.register(
  //     email: 'mt-b-${marca.toLowerCase()}@empresa.mx', password: claveMt, displayName: 'Empresa Beta $marca');
  // final apiB = ApiClient(baseUrl: url, token: duenoB.token);
  // _check('mt: otra organización no ve proveedores ajenos', !(await apiB.suppliers()).any((p) => p.id == provA.id));
  // final e404Prov = await _espera(() => apiB.supplier(provA.id));
  // _check('mt: leer un proveedor ajeno da 404, no 403', e404Prov?.statusCode == 404);
  //
  // // Revocar una invitación pendiente.
  // final inv2 = await apiA.createInvitation('mt-rv-${marca.toLowerCase()}@empresa.mx', ['orders.read']);
  // await apiA.revokeInvitation(inv2.id);
  // final equipo2 = await apiA.team();
  // _check('mt: la invitación revocada figura como revocada',
  //     equipo2.invitations.any((i) => i.id == inv2.id && i.status == 'revoked'));
  // final eRevocada = await _espera(() => anonMt.register(
  //     email: 'mt-rv-${marca.toLowerCase()}@empresa.mx', password: claveMt, displayName: 'Revocada', inviteCode: inv2.code));
  // _check('mt: un código revocado da 422', eRevocada?.statusCode == 422);
  //
  // // Quitar al contador cierra sus sesiones; al dueño no se le puede quitar.
  // final eQuitarDueno = await _espera(() => apiA.removeMember(duenoA.user.id));
  // _check('mt: no se puede quitar al dueño (409)', eQuitarDueno?.statusCode == 409);
  // await apiA.removeMember(ct.user.id);
  // final eCtTras = await _espera(() => apiCt.me());
  // _check('mt: el contador quitado pierde la sesión (401)', eCtTras?.statusCode == 401);
  // final eLoginCt = await _espera(() => anonMt.login(email: correoCt, password: claveMt));
  // _check('mt: el contador quitado no puede volver a entrar (401)', eLoginCt?.statusCode == 401);
  // await apiA.logout();
  // await apiB.logout();

  stdout.writeln(_fallos == 0 ? '\nTODO OK' : '\n$_fallos comprobaciones fallaron');
  exit(_fallos == 0 ? 0 : 1);
}
