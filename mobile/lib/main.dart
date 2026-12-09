import 'package:flutter/material.dart';

import 'api_client.dart';
import 'screens/role_screen.dart';
import 'settings_store.dart';

const String kApiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8080',
);

void main() => runApp(const BovedaApp());

class BovedaApp extends StatefulWidget {
  /// [clientFor] permite inyectar un cliente falso en pruebas. Sin él, la app
  /// usa los ajustes guardados (o los valores de compilación) mediante un
  /// [SettingsController], que [settings] permite sustituir.
  const BovedaApp({
    super.key,
    this.clientFor,
    this.apiUrl = kApiUrl,
    this.settings,
  });

  final ApiClient Function(String role)? clientFor;
  final String apiUrl;
  final SettingsController? settings;

  @override
  State<BovedaApp> createState() => _BovedaAppState();
}

class _BovedaAppState extends State<BovedaApp> {
  late final SettingsController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    final provided = widget.settings;
    _ownsController = provided == null;
    _controller =
        provided ??
        SettingsController(
          store: widget.clientFor == null
              ? SecureSettingsStore()
              // Con un cliente inyectado, los ajustes no tocan el disco.
              : MemorySettingsStore(
                  defaults: AppSettings(
                    apiUrl: widget.apiUrl,
                    ownerToken: '',
                    accountantToken: '',
                  ),
                ),
        );
    if (widget.clientFor == null && !_controller.loaded) _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      await _controller.load();
    } catch (_) {
      // Ajustes ilegibles: se arranca con los valores de compilación.
      await _controller.reset();
      await _controller.load();
    }
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final injected = widget.clientFor;
    return SettingsScope(
      controller: _controller,
      child: MaterialApp(
        title: 'Bóveda PyME',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        ),
        home: injected != null
            ? RoleScreen(
                apiUrl: widget.apiUrl,
                clientFor: injected,
                // Con un cliente inyectado no se exigen tokens.
                tokenMissing: (_) => false,
              )
            : ListenableBuilder(
                listenable: _controller,
                builder: (context, _) {
                  if (!_controller.loaded) {
                    return const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    );
                  }
                  return RoleScreen(
                    apiUrl: _controller.settings.apiUrl,
                    clientFor: _controller.clientFor,
                    tokenMissing: _controller.tokenMissing,
                  );
                },
              ),
      ),
    );
  }
}
