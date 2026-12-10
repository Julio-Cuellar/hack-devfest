import 'package:flutter/material.dart';

import 'api_client.dart';
import 'auth_controller.dart';
import 'models.dart';
import 'screens/login_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/role_screen.dart';
import 'screens/team_screen.dart';
import 'settings_store.dart';
import 'widgets/account_menu.dart';

const String kApiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8080',
);

void main() => runApp(const BovedaApp());

class BovedaApp extends StatefulWidget {
  /// [clientFor] permite inyectar un cliente falso en pruebas (la app arranca
  /// entonces en modo demostración, como siempre). Sin él, la app usa los
  /// ajustes guardados (o los valores de compilación) mediante un
  /// [SettingsController], que [settings] permite sustituir, y restaura la
  /// sesión guardada. [auth] permite sustituir el [AuthController].
  const BovedaApp({
    super.key,
    this.clientFor,
    this.apiUrl = kApiUrl,
    this.settings,
    this.auth,
  });

  final ApiClient Function(String role)? clientFor;
  final String apiUrl;
  final SettingsController? settings;
  final AuthController? auth;

  @override
  State<BovedaApp> createState() => _BovedaAppState();
}

class _BovedaAppState extends State<BovedaApp> {
  late final SettingsController _controller;
  late final bool _ownsController;
  late final AuthController _auth;
  late final bool _ownsAuth;
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late AuthStatus _lastStatus;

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

    final providedAuth = widget.auth;
    _ownsAuth = providedAuth == null;
    _auth =
        providedAuth ??
        AuthController(
          store: widget.clientFor == null
              ? SecureSessionStore()
              : MemorySessionStore(),
          clientFor: _sessionClient,
        );
    _lastStatus = _auth.status;
    _auth.addListener(_onAuthChanged);

    if (_ownsAuth && widget.clientFor != null) {
      // Con un cliente inyectado se arranca en demostración, sin restaurar.
      _auth.enterDemo();
      _lastStatus = _auth.status;
    }
    if (widget.clientFor == null) _boot();
  }

  /// Carga los ajustes (la URL del servidor) y después restaura la sesión.
  Future<void> _boot() async {
    if (!_controller.loaded) await _loadSettings();
    if (!mounted) return;
    if (_ownsAuth) await _auth.restore();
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

  /// Cliente con el token de la sesión; un 401 devuelve a la pantalla de
  /// inicio de sesión.
  ApiClient _sessionClient(String token) {
    final injected = widget.clientFor;
    if (injected != null) return injected(token);
    return ApiClient(
      baseUrl: _controller.settings.apiUrl,
      token: token,
      onUnauthorized: () => _auth.handleUnauthorized(),
    );
  }

  /// Cliente sin token para iniciar sesión o registrarse.
  ApiClient _anonymousClient() {
    final injected = widget.clientFor;
    if (injected != null) return injected('');
    return _controller.buildClient(_controller.settings.apiUrl, '');
  }

  void _onAuthChanged() {
    final status = _auth.status;
    final becameSignedOut =
        status == AuthStatus.signedOut && _lastStatus != AuthStatus.signedOut;
    _lastStatus = status;
    if (becameSignedOut) {
      // Cierra lo que haya quedado apilado sobre la pantalla de inicio.
      _navigatorKey.currentState?.popUntil((r) => r.isFirst);
    }
    final notice = _auth.notice;
    if (notice != null) {
      _auth.clearNotice();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _messengerKey.currentState
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(notice),
              duration: const Duration(seconds: 8),
            ),
          );
      });
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    if (_ownsAuth) _auth.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  Widget _home() {
    final injected = widget.clientFor;
    if (injected == null && !_controller.loaded) return const _Splash();
    switch (_auth.status) {
      case AuthStatus.restoring:
        return const _Splash();
      case AuthStatus.signedOut:
        return LoginScreen(
          api: _anonymousClient(),
          onAuthenticated: _auth.signIn,
          onDemo: _auth.enterDemo,
        );
      case AuthStatus.signedIn:
        return _SignedInHome(key: ValueKey(_auth.session?.token), auth: _auth);
      case AuthStatus.demo:
        return RoleScreen(
          apiUrl: injected != null
              ? widget.apiUrl
              : _controller.settings.apiUrl,
          clientFor: injected ?? _controller.clientFor,
          // Con un cliente inyectado no se exigen tokens.
          tokenMissing: injected != null
              ? (_) => false
              : _controller.tokenMissing,
          onBackToLogin: _auth.exitDemo,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      controller: _controller,
      child: MaterialApp(
        title: 'Bóveda PyME',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigatorKey,
        scaffoldMessengerKey: _messengerKey,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        ),
        home: ListenableBuilder(
          listenable: Listenable.merge([_controller, _auth]),
          builder: (context, _) => _home(),
        ),
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

/// Pantalla de una persona con sesión: usa el rol y los permisos que confirma
/// el servidor y ofrece su menú de cuenta en lugar del selector de rol.
class _SignedInHome extends StatefulWidget {
  const _SignedInHome({super.key, required this.auth});

  final AuthController auth;

  @override
  State<_SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends State<_SignedInHome> {
  Session? _session;
  String? _error;
  bool _loading = false;

  AuthController get _auth => widget.auth;

  @override
  void initState() {
    super.initState();
    final known = _auth.profile;
    if (known != null) {
      _session = _withUser(known);
    } else {
      _load();
    }
  }

  Session _withUser(Session s) => Session(
    role: s.role,
    permissions: s.permissions,
    user: s.user ?? _auth.user,
    organizationId: s.organizationId ?? _auth.session?.organization?.id,
    grants: s.grants,
  );

  Future<void> _load() async {
    final api = _auth.api;
    if (api == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await api.me();
      if (!mounted) return;
      setState(() => _session = _withUser(s));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo cargar tu perfil.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openTeam() {
    final api = _auth.api;
    if (api == null) return;
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => TeamScreen(api: api)));
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.user;
    final session = _session;
    final menu = user == null
        ? const <Widget>[]
        : [
            AccountMenu(
              user: user,
              onSignOut: _auth.signOut,
              // «Equipo» es solo del dueño; al contador ni se le muestra.
              onOpenTeam: session != null && session.isOwner ? _openTeam : null,
            ),
          ];
    if (session != null) {
      return OrdersScreen(
        api: _auth.api!,
        session: session,
        showRoleSwitch: false,
        extraActions: menu,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Bóveda PyME'), actions: menu),
      body: Center(
        child: _loading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error ?? 'No se pudo cargar tu perfil.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _load,
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
