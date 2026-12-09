class Permissions {
  final bool createOrder, rejectOrder, requestReview;

  const Permissions({
    required this.createOrder,
    required this.rejectOrder,
    required this.requestReview,
  });

  factory Permissions.fromJson(Map<String, dynamic> json) => Permissions(
    createOrder: json['createOrder'] == true,
    rejectOrder: json['rejectOrder'] == true,
    requestReview: json['requestReview'] == true,
  );
}

class Session {
  final String role;
  final Permissions permissions;

  const Session({required this.role, required this.permissions});

  factory Session.fromJson(Map<String, dynamic> json) => Session(
    role: _str(json, 'role'),
    permissions: Permissions.fromJson(_map(json['permissions'])),
  );
}

class Supplier {
  final String id, name, network, asset, registeredDestination;

  const Supplier({
    required this.id,
    required this.name,
    required this.network,
    required this.asset,
    required this.registeredDestination,
  });

  factory Supplier.fromJson(Map<String, dynamic> json) => Supplier(
    id: _str(json, 'id'),
    name: _str(json, 'name'),
    network: _str(json, 'network'),
    asset: _str(json, 'asset'),
    registeredDestination: _str(json, 'registeredDestination'),
  );
}

class OrderEvent {
  final String id, type;
  final String? reason, integrationReference, integrationMode;
  final DateTime createdAt;

  const OrderEvent({
    required this.id,
    required this.type,
    this.reason,
    this.integrationReference,
    this.integrationMode,
    required this.createdAt,
  });

  factory OrderEvent.fromJson(Map<String, dynamic> json) => OrderEvent(
    id: _str(json, 'id'),
    type: _str(json, 'type'),
    reason: _strOrNull(json['reason']),
    integrationReference: _strOrNull(json['integrationReference']),
    integrationMode: _strOrNull(json['integrationMode']),
    createdAt: _date(json, 'createdAt'),
  );
}

class Order {
  final String id,
      supplierId,
      supplierName,
      amount,
      network,
      asset,
      requestedDestination,
      registeredDestinationSnapshot,
      status;
  final String? reason, reviewAttemptId;
  final DateTime createdAt, updatedAt;
  final List<OrderEvent> events;

  const Order({
    required this.id,
    required this.supplierId,
    required this.supplierName,
    required this.amount,
    required this.network,
    required this.asset,
    required this.requestedDestination,
    required this.registeredDestinationSnapshot,
    required this.status,
    this.reason,
    this.reviewAttemptId,
    required this.createdAt,
    required this.updatedAt,
    this.events = const [],
  });

  bool get destinationsDiffer =>
      requestedDestination != registeredDestinationSnapshot;

  factory Order.fromJson(Map<String, dynamic> json) {
    final supplier = _map(json['supplier']);
    final rawEvents = json['events'];
    return Order(
      id: _str(json, 'id'),
      supplierId: _str(supplier, 'id'),
      supplierName: _str(supplier, 'name'),
      amount: _amount(json['amount']),
      network: _str(json, 'network'),
      asset: _str(json, 'asset'),
      requestedDestination: _str(json, 'requestedDestination'),
      registeredDestinationSnapshot: _str(
        json,
        'registeredDestinationSnapshot',
      ),
      status: _str(json, 'status'),
      reason: _strOrNull(json['reason']),
      reviewAttemptId: _strOrNull(json['reviewAttemptId']),
      createdAt: _date(json, 'createdAt'),
      updatedAt: _date(json, 'updatedAt'),
      events: rawEvents is List
          ? rawEvents.map((e) => OrderEvent.fromJson(_map(e))).toList()
          : const [],
    );
  }
}

class ReviewResult {
  final Order order;
  final String outcome; // confirmed | read_only | failed | uncertain
  final String? result;
  final String integrationMode, integrationLabel;

  const ReviewResult({
    required this.order,
    required this.outcome,
    this.result,
    required this.integrationMode,
    required this.integrationLabel,
  });

  factory ReviewResult.fromJson(Map<String, dynamic> json) {
    final integration = _map(json['integration']);
    return ReviewResult(
      order: Order.fromJson(_map(json['order'])),
      outcome: _str(json, 'outcome'),
      result: _strOrNull(json['result']),
      integrationMode: _str(integration, 'mode'),
      integrationLabel: _str(integration, 'label'),
    );
  }
}

class IntegrationStatus {
  final String status, label, operation, network;

  const IntegrationStatus({
    required this.status,
    required this.label,
    required this.operation,
    required this.network,
  });

  factory IntegrationStatus.fromJson(Map<String, dynamic> json) =>
      IntegrationStatus(
        status: _str(json, 'status'),
        label: _str(json, 'label'),
        operation: _str(json, 'operation'),
        network: _str(json, 'network'),
      );
}

/// code: unauthorized|forbidden|not_found|invalid_state|validation_failed|
/// tangem_not_connected|network_error|unknown
class ApiException implements Exception {
  final int statusCode;
  final String code, message;
  final Map<String, String> fields;
  final Order? order;

  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.fields = const {},
    this.order,
  });

  @override
  String toString() => message;
}

String _str(Map<String, dynamic> json, String key) {
  final v = json[key];
  if (v == null) throw FormatException('Falta el campo "$key".');
  return v.toString();
}

String? _strOrNull(Object? v) => v?.toString();

Map<String, dynamic> _map(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  throw const FormatException('Se esperaba un objeto.');
}

DateTime _date(Map<String, dynamic> json, String key) =>
    DateTime.parse(_str(json, key));

/// El importe siempre es texto; si llegara como número se conserva su texto.
String _amount(Object? v) {
  if (v == null) throw const FormatException('Falta el campo "amount".');
  return v.toString();
}
