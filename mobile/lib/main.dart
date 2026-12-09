import 'package:flutter/material.dart';

import 'api_client.dart';
import 'screens/role_screen.dart';

const String kApiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8080',
);
const String _ownerToken = String.fromEnvironment('OWNER_TOKEN');
const String _accountantToken = String.fromEnvironment('ACCOUNTANT_TOKEN');

String _tokenFor(String role) =>
    role == 'owner' ? _ownerToken : _accountantToken;

ApiClient _realClient(String role) =>
    ApiClient(baseUrl: kApiUrl, token: _tokenFor(role));

void main() => runApp(const BovedaApp());

class BovedaApp extends StatelessWidget {
  /// [clientFor] permite inyectar un cliente falso en pruebas; por defecto se
  /// construye un [ApiClient] real con las claves --dart-define.
  const BovedaApp({super.key, this.clientFor, this.apiUrl = kApiUrl});

  final ApiClient Function(String role)? clientFor;
  final String apiUrl;

  @override
  Widget build(BuildContext context) {
    final injected = clientFor;
    return MaterialApp(
      title: 'Bóveda PyME',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: RoleScreen(
        apiUrl: apiUrl,
        clientFor: injected ?? _realClient,
        // Con un cliente inyectado no se exigen tokens.
        tokenMissing: (role) => injected == null && _tokenFor(role).isEmpty,
      ),
    );
  }
}
