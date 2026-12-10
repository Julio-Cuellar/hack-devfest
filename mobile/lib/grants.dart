/// Permisos por función del contrato multiempresa. El servidor es quien
/// decide; la app solo los usa para mostrar u ocultar acciones.
class Grants {
  const Grants._();

  static const suppliersRead = 'suppliers.read';
  static const suppliersCreate = 'suppliers.create';
  static const ordersRead = 'orders.read';
  static const ordersCreate = 'orders.create';
  static const changesRequest = 'changes.request';
  static const advisorUse = 'advisor.use';

  /// Los seis permisos, en el orden del contrato.
  static const all = [
    suppliersRead,
    suppliersCreate,
    ordersRead,
    ordersCreate,
    changesRequest,
    advisorUse,
  ];

  /// Nombre corto en español; un permiso desconocido se muestra tal cual.
  static String label(String grant) => switch (grant) {
    suppliersRead => 'Ver proveedores',
    suppliersCreate => 'Dar de alta proveedores',
    ordersRead => 'Ver órdenes',
    ordersCreate => 'Crear órdenes',
    changesRequest => 'Pedir cambio de cuenta',
    advisorUse => 'Usar el asesor de créditos',
    _ => grant,
  };

  /// Qué permite hacer; vacío si el permiso es desconocido.
  static String description(String grant) => switch (grant) {
    suppliersRead => 'Consultar la lista de proveedores y su historial.',
    suppliersCreate =>
      'Registrar proveedores nuevos para que el dueño los verifique.',
    ordersRead => 'Consultar las órdenes de pago y su estado.',
    ordersCreate => 'Capturar órdenes de pago para un proveedor verificado.',
    changesRequest =>
      'Solicitar que cambie la cuenta de destino de un proveedor.',
    advisorUse =>
      'Consultar el asesor antes de aceptar un crédito o una compra.',
    _ => '',
  };

  /// Los permisos de [granted] en el orden del contrato; los desconocidos van
  /// al final, sin repetir.
  static List<String> ordered(Iterable<String> granted) {
    final set = granted.toSet();
    return [
      for (final g in all)
        if (set.contains(g)) g,
      ...set.where((g) => !all.contains(g)).toList()..sort(),
    ];
  }
}
