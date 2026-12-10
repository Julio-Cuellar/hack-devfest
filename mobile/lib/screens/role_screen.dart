import 'package:flutter/material.dart';

import '../api_client.dart';
import '../models.dart';
import '../widgets/labels.dart';
import 'orders_screen.dart';
import 'settings_screen.dart';

class RoleScreen extends StatefulWidget {
  const RoleScreen({
    super.key,
    required this.apiUrl,
    required this.clientFor,
    required this.tokenMissing,
    this.onBackToLogin,
  });

  final String apiUrl;
  final ApiClient Function(String role) clientFor;
  final bool Function(String role) tokenMissing;

  /// Si se da, se ofrece volver al inicio de sesión (modo demostración).
  final VoidCallback? onBackToLogin;

  @override
  State<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends State<RoleScreen> {
  String? _loadingRole;
  String? _chosen; // rol elegido ('owner' | 'accountant')
  Session? _session;
  String? _error;

  Future<void> _enter(String role) async {
    if (_loadingRole != null) return;
    setState(() {
      _chosen = role;
      _session = null;
      _error = null;
    });
    if (widget.tokenMissing(role)) {
      setState(() {
        _error =
            'Falta el token de ${roleLabel(role)}. Configúralo en Ajustes '
            '(engranaje) o ejecuta con '
            '--dart-define=${role == 'owner' ? 'OWNER_TOKEN' : 'ACCOUNTANT_TOKEN'}=<token>.';
      });
      return;
    }
    setState(() => _loadingRole = role);
    try {
      final session = await widget.clientFor(role).me();
      if (!mounted) return;
      setState(() => _session = session);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Error inesperado: $e');
    } finally {
      if (mounted) setState(() => _loadingRole = null);
    }
  }

  Future<void> _openSettings() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
    if (!mounted) return;
    // Los ajustes pueden haber cambiado la URL o los tokens: se vuelve a
    // elegir rol para no seguir con una sesión de la configuración anterior.
    setState(() {
      _chosen = null;
      _session = null;
      _error = null;
    });
  }

  void _continue() {
    final role = _chosen!;
    final session = _session!;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            OrdersScreen(api: widget.clientFor(role), session: session),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _loadingRole == null ? _openSettings : null,
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const SizedBox(height: 16),
            Icon(
              Icons.shield_outlined,
              size: 48,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              'Bóveda PyME',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Elige con qué rol quieres entrar',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            _RoleCard(
              icon: Icons.business_center_outlined,
              title: 'Entrar como Dueño',
              loading: _loadingRole == 'owner',
              enabled: _loadingRole == null,
              onTap: () => _enter('owner'),
            ),
            const SizedBox(height: 12),
            _RoleCard(
              icon: Icons.calculate_outlined,
              title: 'Entrar como Contador',
              loading: _loadingRole == 'accountant',
              enabled: _loadingRole == null,
              onTap: () => _enter('accountant'),
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Card(
                color: theme.colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              ),
            if (_session != null)
              _SessionPanel(_session!, onContinue: _continue),
            const SizedBox(height: 16),
            if (widget.onBackToLogin != null)
              Center(
                child: TextButton.icon(
                  onPressed: _loadingRole == null ? widget.onBackToLogin : null,
                  icon: const Icon(Icons.login),
                  label: const Text('Volver al inicio de sesión'),
                ),
              ),
            Text(
              'API: ${widget.apiUrl}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.loading,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool loading, enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Row(
            children: [
              Icon(icon, size: 36),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (loading)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionPanel extends StatelessWidget {
  const _SessionPanel(this.session, {required this.onContinue});

  final Session session;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final p = session.permissions;
    Widget perm(String label, bool ok) => Row(
      children: [
        Icon(
          ok ? Icons.check_circle : Icons.cancel_outlined,
          size: 18,
          color: ok ? Colors.green.shade700 : Colors.grey,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
      ],
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Rol del servidor: ${roleLabel(session.role)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            perm('Puede crear órdenes', p.createOrder),
            perm('Puede solicitar revisión', p.requestReview),
            perm('Puede rechazar órdenes', p.rejectOrder),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onContinue,
                child: const Text('Continuar a las órdenes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
