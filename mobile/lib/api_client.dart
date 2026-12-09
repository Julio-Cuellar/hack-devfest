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
  }) : _base = baseUrl.endsWith('/')
           ? baseUrl.substring(0, baseUrl.length - 1)
           : baseUrl,
       // ignore: prefer_initializing_formals
       _token = token,
       _http = httpClient ?? http.Client();

  static const _timeout = Duration(seconds: 15);

  final String _base;
  final String _token;
  final http.Client _http;

  Future<Session> me() => _call('GET', '/api/me', Session.fromJson);

  Future<IntegrationStatus> integration() =>
      _call('GET', '/api/integration/tangem', IntegrationStatus.fromJson);

  Future<List<Supplier>> suppliers() =>
      _call('GET', '/api/suppliers', (j) => _list(j, Supplier.fromJson));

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
  }) async {
    final decoded = await _send(method, path, body: body);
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
  }) async {
    final request = http.Request(method, Uri.parse('$_base$path'))
      ..headers['Authorization'] = 'Bearer $_token'
      ..headers['Accept'] = 'application/json'
      ..headers['Content-Type'] = 'application/json';
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _http.send(request).timeout(_timeout),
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
      if (decoded == null) throw _unreadable(response.statusCode);
      return decoded;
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
