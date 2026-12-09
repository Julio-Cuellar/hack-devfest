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

  stdout.writeln(_fallos == 0 ? '\nTODO OK' : '\n$_fallos comprobaciones fallaron');
  exit(_fallos == 0 ? 0 : 1);
}
