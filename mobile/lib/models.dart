import 'grants.dart';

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

/// Persona que inició sesión con correo y contraseña.
class AuthUser {
  final String id, email, displayName, role; // role: owner | accountant
  final DateTime? createdAt;

  const AuthUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.createdAt,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: _str(json, 'id'),
    email: _str(json, 'email'),
    displayName: _str(json, 'displayName'),
    role: _str(json, 'role'),
    createdAt: _dateOrNull(json['createdAt']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'displayName': displayName,
    'role': role,
    'createdAt': ?createdAt?.toUtc().toIso8601String(),
  };
}

/// Empresa a la que pertenece la persona.
class Organization {
  final String id, name;

  const Organization({required this.id, required this.name});

  factory Organization.fromJson(Map<String, dynamic> json) =>
      Organization(id: _str(json, 'id'), name: _str(json, 'name'));

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

/// Sesión devuelta por registro e inicio de sesión. El [token] es un secreto:
/// nunca se escribe en logs, mensajes ni [toString].
class AuthSession {
  final String token;
  final DateTime expiresAt;
  final AuthUser user;

  /// Nula en sesiones guardadas antes de multiempresa.
  final Organization? organization;

  /// Permisos que anuncia el servidor; ausentes significa ninguno. La
  /// autoridad es el servidor, que los vuelve a comprobar en cada petición.
  final Set<String> grants;

  const AuthSession({
    required this.token,
    required this.expiresAt,
    required this.user,
    this.organization,
    this.grants = const {},
  });

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    final org = json['organization'];
    return AuthSession(
      token: _str(json, 'token'),
      expiresAt: _date(json, 'expiresAt'),
      user: AuthUser.fromJson(_map(json['user'])),
      organization: org == null ? null : Organization.fromJson(_map(org)),
      grants: _stringSet(json['grants']) ?? const {},
    );
  }

  /// Para guardar la sesión en el almacén seguro.
  Map<String, dynamic> toJson() => {
    'token': token,
    'expiresAt': expiresAt.toUtc().toIso8601String(),
    'user': user.toJson(),
    'organization': ?organization?.toJson(),
    'grants': grants.toList(),
  };

  AuthSession copyWith({Organization? organization, Set<String>? grants}) =>
      AuthSession(
        token: token,
        expiresAt: expiresAt,
        user: user,
        organization: organization ?? this.organization,
        grants: grants ?? this.grants,
      );

  /// Verdadero si [expiresAt] ya llegó.
  bool get isExpired => !expiresAt.isAfter(DateTime.now());

  @override
  String toString() => 'AuthSession(user: ${user.id}, token: oculto)';
}

class Session {
  final String role;
  final Permissions permissions;

  /// Nulo con los tokens de demostración.
  final AuthUser? user;

  /// Empresa de la persona; nula con los tokens de demostración antiguos.
  final String? organizationId;

  /// Permisos por función. Sin ellos no se concede nada: quien construye una
  /// sesión a mano debe darlos de forma explícita.
  final Set<String> grants;

  const Session({
    required this.role,
    required this.permissions,
    this.user,
    this.organizationId,
    this.grants = const {},
  });

  bool get isOwner => role == 'owner';

  /// El dueño tiene todos los permisos; el contador, solo los concedidos.
  bool can(String grant) => isOwner || grants.contains(grant);

  factory Session.fromJson(Map<String, dynamic> json) {
    final rawUser = json['user'];
    // Sin `grants`: ninguno, salvo con un token de demostración (sin usuario),
    // que conserva todos.
    final grants =
        _stringSet(json['grants']) ??
        (rawUser == null ? Grants.all.toSet() : <String>{});
    return Session(
      role: _str(json, 'role'),
      permissions: Permissions.fromJson(_map(json['permissions'])),
      user: rawUser == null ? null : AuthUser.fromJson(_map(rawUser)),
      organizationId: _strOrNull(json['organizationId']),
      grants: grants,
    );
  }
}

/// Persona del equipo de la empresa (`GET /api/team`).
class TeamMember {
  final String id, email, displayName;
  final String role; // owner | accountant
  final Set<String> permissions;
  final DateTime? createdAt;

  /// Falso si el dueño la quitó del equipo.
  final bool active;

  const TeamMember({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.permissions = const {},
    this.createdAt,
    this.active = true,
  });

  bool get isOwner => role == 'owner';

  factory TeamMember.fromJson(Map<String, dynamic> json) => TeamMember(
    id: _str(json, 'id'),
    email: _str(json, 'email'),
    displayName: _str(json, 'displayName'),
    role: _str(json, 'role'),
    permissions: _stringSet(json['permissions']) ?? const {},
    createdAt: _dateOrNull(json['createdAt']),
    active: json['active'] != false,
  );
}

/// Invitación de un solo uso. El [code] solo llega al crearla; las demás
/// respuestas no lo traen y nunca se muestra de nuevo.
class TeamInvitation {
  final String id, email;
  final Set<String> permissions;
  final DateTime expiresAt;

  /// pending | accepted | revoked | expired
  final String status;
  final String? code;

  const TeamInvitation({
    required this.id,
    required this.email,
    this.permissions = const {},
    required this.expiresAt,
    this.status = 'pending',
    this.code,
  });

  bool get isPending => status == 'pending';

  factory TeamInvitation.fromJson(Map<String, dynamic> json) => TeamInvitation(
    id: _str(json, 'id'),
    email: _str(json, 'email'),
    permissions: _stringSet(json['permissions']) ?? const {},
    expiresAt: _date(json, 'expiresAt'),
    status: _strOrNull(json['status']) ?? 'pending',
    code: _strOrNull(json['code']),
  );

  @override
  String toString() => 'TeamInvitation(id: $id, status: $status, code: oculto)';
}

class TeamOverview {
  final List<TeamMember> members;
  final List<TeamInvitation> invitations;

  const TeamOverview({this.members = const [], this.invitations = const []});

  factory TeamOverview.fromJson(Map<String, dynamic> json) => TeamOverview(
    members: _objects(json['members'], TeamMember.fromJson),
    invitations: _objects(json['invitations'], TeamInvitation.fromJson),
  );
}

/// Solicitud de cambio de cuenta de un proveedor.
class DestinationChange {
  final String id, previousDestination, newDestination, reason;
  final String status; // pending | approved | rejected
  final String? decisionReason;
  final DateTime createdAt;
  final DateTime? decidedAt;

  const DestinationChange({
    required this.id,
    required this.previousDestination,
    required this.newDestination,
    required this.reason,
    required this.status,
    this.decisionReason,
    required this.createdAt,
    this.decidedAt,
  });

  factory DestinationChange.fromJson(Map<String, dynamic> json) =>
      DestinationChange(
        id: _str(json, 'id'),
        previousDestination: _str(json, 'previousDestination'),
        newDestination: _str(json, 'newDestination'),
        reason: _str(json, 'reason'),
        status: _str(json, 'status'),
        decisionReason: _strOrNull(json['decisionReason']),
        createdAt: _date(json, 'createdAt'),
        decidedAt: _dateOrNull(json['decidedAt']),
      );
}

class SupplierEvent {
  final String id, type;
  final String? reason, changeId;
  final DateTime createdAt;

  const SupplierEvent({
    required this.id,
    required this.type,
    this.reason,
    this.changeId,
    required this.createdAt,
  });

  factory SupplierEvent.fromJson(Map<String, dynamic> json) => SupplierEvent(
    id: _str(json, 'id'),
    type: _str(json, 'type'),
    reason: _strOrNull(json['reason']),
    changeId: _strOrNull(json['changeId']),
    createdAt: _date(json, 'createdAt'),
  );
}

class Supplier {
  final String id, name, network, asset, registeredDestination;

  /// pending_verification | verified | rejected. Las respuestas antiguas sin
  /// este campo se consideran verificadas.
  final String status;
  final DateTime? createdAt;
  final DestinationChange? pendingChange;

  const Supplier({
    required this.id,
    required this.name,
    required this.network,
    required this.asset,
    required this.registeredDestination,
    this.status = 'verified',
    this.createdAt,
    this.pendingChange,
  });

  bool get isVerified => status == 'verified';

  factory Supplier.fromJson(Map<String, dynamic> json) {
    final pending = json['pendingChange'];
    return Supplier(
      id: _str(json, 'id'),
      name: _str(json, 'name'),
      network: _str(json, 'network'),
      asset: _str(json, 'asset'),
      registeredDestination: _str(json, 'registeredDestination'),
      status: _strOrNull(json['status']) ?? 'verified',
      createdAt: _dateOrNull(json['createdAt']),
      pendingChange: pending == null
          ? null
          : DestinationChange.fromJson(_map(pending)),
    );
  }
}

/// Proveedor con su historial y sus solicitudes de cambio de cuenta.
class SupplierDetail {
  final Supplier supplier;
  final List<SupplierEvent> events; // más reciente al final
  final List<DestinationChange> destinationChanges; // más reciente primero

  const SupplierDetail({
    required this.supplier,
    this.events = const [],
    this.destinationChanges = const [],
  });

  factory SupplierDetail.fromJson(Map<String, dynamic> json) => SupplierDetail(
    supplier: Supplier.fromJson(json),
    events: _objects(json['events'], SupplierEvent.fromJson),
    destinationChanges: _objects(
      json['destinationChanges'],
      DestinationChange.fromJson,
    ),
  );
}

class ChangeDecision {
  final SupplierDetail supplier;
  final int blockedOrders;

  const ChangeDecision({required this.supplier, required this.blockedOrders});

  factory ChangeDecision.fromJson(Map<String, dynamic> json) => ChangeDecision(
    supplier: SupplierDetail.fromJson(_map(json['supplier'])),
    blockedOrders: _int(json, 'blockedOrders'),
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

class AdvisorStatus {
  final String status; // connected | not_connected
  final bool llm;
  final String label;

  const AdvisorStatus({
    required this.status,
    required this.llm,
    required this.label,
  });

  bool get connected => status == 'connected';

  factory AdvisorStatus.fromJson(Map<String, dynamic> json) => AdvisorStatus(
    status: _str(json, 'status'),
    llm: json['llm'] == true,
    label: _str(json, 'label'),
  );
}

class AdvisorImage {
  final String mediaType; // image/jpeg | image/png | image/webp
  final String dataBase64;

  const AdvisorImage({required this.mediaType, required this.dataBase64});

  Map<String, dynamic> toJson() => {
    'mediaType': mediaType,
    'dataBase64': dataBase64,
  };
}

/// Formulario guiado del asesor. Los importes viajan como texto.
class AdvisorForm {
  final Map<String, dynamic> json;

  AdvisorForm.store({
    String? product,
    required String cashPrice,
    String? downPayment,
    required String payment,
    required String periodicity,
    required int numberOfPayments,
    String? initialFee,
    String? periodicFee,
  }) : json = {
         'kind': 'tienda',
         'product': ?product,
         'cashPrice': cashPrice,
         'downPayment': ?downPayment,
         'payment': payment,
         'periodicity': periodicity,
         'numberOfPayments': numberOfPayments,
         'initialFee': ?initialFee,
         'periodicFee': ?periodicFee,
       };

  AdvisorForm.loan({
    required String lenderName,
    String? legalName,
    required String offeredAmount,
    required String depositedAmount,
    required String totalToPay,
    required int termDays,
    bool asksAdvance = false,
    bool asksContacts = false,
    bool asksPhotos = false,
    bool pressure = false,
  }) : json = {
         'kind': 'prestamo',
         'lenderName': lenderName,
         'legalName': ?legalName,
         'offeredAmount': offeredAmount,
         'depositedAmount': depositedAmount,
         'totalToPay': totalToPay,
         'termDays': termDays,
         'asksAdvance': asksAdvance,
         'asksContacts': asksContacts,
         'asksPhotos': asksPhotos,
         'pressure': pressure,
       };

  AdvisorForm.collection() : json = const {'kind': 'cobranza'};
}

class AdvisorReply {
  final String action; // answer | clarify
  final String text;
  final String? semaphore; // red | yellow | green | gray | null
  final String kind; // tienda | prestamo | cobranza | unknown
  final List<String> warnings;

  const AdvisorReply({
    required this.action,
    required this.text,
    this.semaphore,
    required this.kind,
    this.warnings = const [],
  });

  bool get needsClarification => action == 'clarify';

  factory AdvisorReply.fromJson(Map<String, dynamic> json) {
    final raw = json['warnings'];
    return AdvisorReply(
      action: _str(json, 'action'),
      text: _str(json, 'text'),
      semaphore: _strOrNull(json['semaphore']),
      kind: _strOrNull(json['kind']) ?? 'unknown',
      warnings: raw is List ? raw.map((e) => e.toString()).toList() : const [],
    );
  }
}

/// code: unauthorized|forbidden|not_found|invalid_state|validation_failed|
/// too_many_attempts|tangem_not_connected|advisor_not_connected|network_error|
/// unknown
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

DateTime? _dateOrNull(Object? v) => v == null ? null : DateTime.parse('$v');

int _int(Map<String, dynamic> json, String key) {
  final v = json[key];
  if (v is int) return v;
  if (v is num) return v.toInt();
  throw FormatException('Falta el campo "$key".');
}

/// Conjunto de textos de una lista JSON; nulo si no es una lista. Ignora lo
/// que no sea texto.
Set<String>? _stringSet(Object? v) =>
    v is List ? {for (final e in v) ?(e is String ? e : null)} : null;

List<T> _objects<T>(Object? raw, T Function(Map<String, dynamic>) parse) =>
    raw is List ? raw.map((e) => parse(_map(e))).toList() : <T>[];
