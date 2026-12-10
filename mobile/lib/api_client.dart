import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'models.dart';

class ApiClient {
  ApiClient({
    required String baseUrl,
    required String token,
    http.Client? httpClient,
    void Function()? onUnauthorized,
  }) : _base = baseUrl.endsWith('/')
           ? baseUrl.substring(0, baseUrl.length - 1)
           : baseUrl,
       // ignore: prefer_initializing_formals
       _token = token,
       // ignore: prefer_initializing_formals
       _onUnauthorized = onUnauthorized,
       _http = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 15);
  static const _adviseTimeout = Duration(seconds: 45);

  final String _base;
  final String _token;
  final http.Client _http;

  /// Se avisa cuando una petición con token recibe 401 (sesión vencida o
  /// revocada). Sin token (inicio de sesión, registro) nunca se avisa.
  final void Function()? _onUnauthorized;

  Future<Session> me() => _call('GET', '/api/me', Session.fromJson);

  /// Crea la cuenta e inicia sesión. Sin [inviteCode] se crea una empresa y su
  /// dueño; con él, la persona se une como contador a la empresa que invitó.
  /// Ni la contraseña ni el código se conservan ni aparecen en excepciones.
  Future<AuthSession> register({
    required String email,
    required String password,
    required String displayName,
    String? role,
    String? inviteCode,
  }) {
    final code = inviteCode?.trim() ?? '';
    return _call(
      'POST',
      '/api/auth/register',
      AuthSession.fromJson,
      body: {
        'email': email,
        'password': password,
        'displayName': displayName,
        'role': ?role,
        if (code.isNotEmpty) 'inviteCode': code,
      },
    );
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) => _call(
    'POST',
    '/api/auth/login',
    AuthSession.fromJson,
    body: {'email': email, 'password': password},
  );

  /// Revoca la sesión del token de este cliente (204 sin cuerpo).
  Future<void> logout() => _send('POST', '/api/auth/logout', expectEmpty: true);

  /// Miembros e invitaciones de la empresa (solo el dueño).
  Future<TeamOverview> team() =>
      _call('GET', '/api/team', TeamOverview.fromJson);

  /// El código de la respuesta es la única vez que se entrega en claro.
  Future<TeamInvitation> createInvitation(
    String email,
    Iterable<String> permissions,
  ) => _call(
    'POST',
    '/api/team/invitations',
    TeamInvitation.fromJson,
    body: {'email': email, 'permissions': permissions.toList()},
  );

  Future<TeamMember> updateMemberPermissions(
    String id,
    Iterable<String> permissions,
  ) => _call(
    'PUT',
    '/api/team/members/${Uri.encodeComponent(id)}/permissions',
    TeamMember.fromJson,
    body: {'permissions': permissions.toList()},
  );

  /// Deshabilita al contador y cierra sus sesiones (204 sin cuerpo).
  Future<void> removeMember(String id) => _send(
    'DELETE',
    '/api/team/members/${Uri.encodeComponent(id)}',
    expectEmpty: true,
  );

  /// Revoca una invitación pendiente (204 sin cuerpo).
  Future<void> revokeInvitation(String id) => _send(
    'DELETE',
    '/api/team/invitations/${Uri.encodeComponent(id)}',
    expectEmpty: true,
  );

  Future<IntegrationStatus> integration() =>
      _call('GET', '/api/integration/tangem', IntegrationStatus.fromJson);

  Future<List<Supplier>> suppliers() =>
      _call('GET', '/api/suppliers', (j) => _list(j, Supplier.fromJson));

  Future<SupplierDetail> supplier(String id) => _call(
    'GET',
    '/api/suppliers/${Uri.encodeComponent(id)}',
    SupplierDetail.fromJson,
  );

  Future<SupplierDetail> createSupplier({
    required String name,
    required String network,
    required String asset,
    required String registeredDestination,
  }) => _call(
    'POST',
    '/api/suppliers',
    SupplierDetail.fromJson,
    body: {
      'name': name,
      'network': network,
      'asset': asset,
      'registeredDestination': registeredDestination,
    },
  );

  Future<SupplierDetail> verifySupplier(String id) => _call(
    'POST',
    '/api/suppliers/${Uri.encodeComponent(id)}/verify',
    SupplierDetail.fromJson,
  );

  Future<SupplierDetail> rejectSupplier(String id, String reason) => _call(
    'POST',
    '/api/suppliers/${Uri.encodeComponent(id)}/reject',
    SupplierDetail.fromJson,
    body: {'reason': reason},
  );

  Future<SupplierDetail> requestDestinationChange(
    String id, {
    required String newDestination,
    required String reason,
  }) => _call(
    'POST',
    '/api/suppliers/${Uri.encodeComponent(id)}/destination-changes',
    SupplierDetail.fromJson,
    body: {'newDestination': newDestination, 'reason': reason},
  );

  Future<ChangeDecision> approveDestinationChange(String id, String changeId) =>
      _call(
        'POST',
        '/api/suppliers/${Uri.encodeComponent(id)}/destination-changes/'
            '${Uri.encodeComponent(changeId)}/approve',
        ChangeDecision.fromJson,
      );

  Future<ChangeDecision> rejectDestinationChange(
    String id,
    String changeId,
    String reason,
  ) => _call(
    'POST',
    '/api/suppliers/${Uri.encodeComponent(id)}/destination-changes/'
        '${Uri.encodeComponent(changeId)}/reject',
    ChangeDecision.fromJson,
    body: {'reason': reason},
  );

  Future<AdvisorStatus> advisorStatus() =>
      _call('GET', '/api/advisor/status', AdvisorStatus.fromJson);

  /// Nada del cuerpo se conserva ni se escribe en logs o excepciones.
  Future<AdvisorReply> advise({
    List<String> messages = const [],
    AdvisorImage? image,
    AdvisorForm? form,
  }) => _call(
    'POST',
    '/api/advisor/messages',
    AdvisorReply.fromJson,
    body: {
      'messages': [
        for (final m in messages) {'text': m},
      ],
      'image': ?image?.toJson(),
      'form': ?form?.json,
    },
    timeout: _adviseTimeout,
  );

  Future<List<Order>> orders() =>
      _call('GET', '/api/orders', (j) => _list(j, Order.fromJson));

  Future<Order> order(String id) =>
      _call('GET', '/api/orders/${Uri.encodeComponent(id)}', Order.fromJson);

  Future<Order> createOrder({
    required String supplierId,
    required String amount,
    required String requestedDestination,
  }) => _call(
    'POST',
    '/api/orders',
    Order.fromJson,
    body: {
      'supplierId': supplierId,
      'amount': amount,
      'requestedDestination': requestedDestination,
    },
  );

  Future<Order> reject(String id, String reason) => _call(
    'POST',
    '/api/orders/${Uri.encodeComponent(id)}/reject',
    Order.fromJson,
    body: {'reason': reason},
  );

  Future<ReviewResult> review(String id) => _call(
    'POST',
    '/api/orders/${Uri.encodeComponent(id)}/review',
    ReviewResult.fromJson,
  );

  static List<T> _list<T>(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) parse,
  ) {
    final items = json['items'];
    if (items is! List) throw const FormatException('Falta "items".');
    return items
        .map((e) => parse(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<T> _call<T>(
    String method,
    String path,
    T Function(Map<String, dynamic>) parse, {
    Map<String, Object?>? body,
    Duration timeout = _timeout,
  }) async {
    final decoded = await _send(method, path, body: body, timeout: timeout);
    try {
      if (decoded is! Map) {
        throw const FormatException('Se esperaba un objeto.');
      }
      return parse(Map<String, dynamic>.from(decoded));
    } on FormatException {
      throw _unreadable(200);
    } on TypeError {
      throw _unreadable(200);
    }
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, Object?>? body,
    Duration timeout = _timeout,
    bool expectEmpty = false,
  }) async {
    final request = http.Request(method, Uri.parse('$_base$path'))
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (_token.isNotEmpty) request.headers['Authorization'] = 'Bearer $_token';
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(timeout),
      );
    } on TimeoutException {
      throw _networkError('El servidor tardó demasiado en responder.');
    } on SocketException {
      throw _networkError(
        'No se pudo conectar con el servidor. Revisa tu conexión.',
      );
    } on http.ClientException {
      throw _networkError(
        'No se pudo conectar con el servidor. Revisa tu conexión.',
      );
    } on HandshakeException {
      throw _networkError('No se pudo establecer una conexión segura.');
    } catch (_) {
      throw _networkError('No se pudo completar la petición.');
    }

    final decoded = _decode(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded == null && !expectEmpty) {
        throw _unreadable(response.statusCode);
      }
      return decoded;
    }
    if (response.statusCode == 401 && _token.isNotEmpty) {
      _onUnauthorized?.call();
    }
    throw _errorFrom(response.statusCode, decoded);
  }

  Object? _decode(http.Response response) {
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (text.trim().isEmpty) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  ApiException _networkError(String message) =>
      ApiException(statusCode: 0, code: 'network_error', message: message);

  ApiException _unreadable(int status) => ApiException(
    statusCode: status,
    code: 'unknown',
    message: 'La respuesta del servidor no es válida.',
  );

  ApiException _errorFrom(int status, Object? decoded) {
    var code = _codeForStatus(status);
    var message = 'Ocurrió un error inesperado (HTTP $status).';
    var fields = <String, String>{};
    Order? order;
    try {
      if (decoded is Map) {
        final error = decoded['error'];
        if (error is Map) {
          if (error['code'] is String) code = error['code'] as String;
          if (error['message'] is String) message = error['message'] as String;
          fields = _fields(error['fields']);
        }
        final rawOrder = decoded['order'];
        if (rawOrder is Map) {
          order = Order.fromJson(Map<String, dynamic>.from(rawOrder));
        }
      }
    } on FormatException {
      order = null;
    } on TypeError {
      order = null;
    }
    return ApiException(
      statusCode: status,
      code: code,
      message: message,
      fields: fields,
      order: order,
    );
  }

  static String _codeForStatus(int status) => switch (status) {
    401 => 'unauthorized',
    403 => 'forbidden',
    404 => 'not_found',
    409 => 'invalid_state',
    422 => 'validation_failed',
    429 => 'too_many_attempts',
    503 => 'tangem_not_connected',
    _ => 'unknown',
  };

  /// El servidor envía `fields` como lista de {field, message}; también se
  /// acepta un mapa campo -> mensaje.
  static Map<String, String> _fields(Object? raw) {
    final out = <String, String>{};
    if (raw is List) {
      for (final item in raw) {
        if (item is Map && item['field'] != null) {
          out.putIfAbsent(
            item['field'].toString(),
            () => '${item['message'] ?? ''}',
          );
        }
      }
    } else if (raw is Map) {
      raw.forEach((k, v) => out[k.toString()] = v.toString());
    }
    return out;
  }
}
