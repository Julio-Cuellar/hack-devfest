import 'package:flutter/material.dart';

import '../models.dart';
import '../settings_store.dart';
import '../widgets/labels.dart';

/// Ajustes de conexión: URL del servidor y tokens de cada rol. Los tokens se
/// muestran ocultos y nunca se copian a mensajes, logs ni excepciones.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _ProbeResult {
  const _ProbeResult(this.message, {required this.ok});

  final String message;
  final bool ok;
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _url;
  late final TextEditingController _owner;
  late final TextEditingController _accountant;
  late SettingsController _controller;
  bool _initialized = false;
  bool _showOwner = false, _showAccountant = false;
  bool _busy = false;
  List<_ProbeResult>? _results;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = SettingsScope.of(context);
    if (!_initialized) {
      _initialized = true;
      final s = _controller.settings;
      _url = TextEditingController(text: s.apiUrl);
      _owner = TextEditingController(text: s.ownerToken);
      _accountant = TextEditingController(text: s.accountantToken);
    }
  }

  @override
  void dispose() {
    _url.dispose();
    _owner.dispose();
    _accountant.dispose();
    super.dispose();
  }

  AppSettings get _typed => AppSettings(
    apiUrl: _url.text.trim(),
    ownerToken: _owner.text.trim(),
    accountantToken: _accountant.text.trim(),
  );

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await _controller.save(_typed);
      if (!mounted) return;
      _snack('Ajustes guardados');
    } catch (_) {
      if (!mounted) return;
      _snack('No se pudieron guardar los ajustes.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    setState(() => _busy = true);
    try {
      await _controller.reset();
      if (!mounted) return;
      final s = _controller.settings;
      setState(() {
        _url.text = s.apiUrl;
        _owner.text = s.ownerToken;
        _accountant.text = s.accountantToken;
        _results = null;
      });
      _snack('Se restablecieron los valores de compilación');
    } catch (_) {
      if (!mounted) return;
      _snack('No se pudieron restablecer los ajustes.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _probe() async {
    if (!_formKey.currentState!.validate()) return;
    final s = _typed;
    final roles = [
      for (final role in const ['owner', 'accountant'])
        if (s.tokenFor(role).isNotEmpty) role,
    ];
    if (roles.isEmpty) {
      setState(
        () => _results = const [
          _ProbeResult('No hay tokens configurados.', ok: false),
        ],
      );
      return;
    }
    setState(() {
      _busy = true;
      _results = null;
    });
    final results = <_ProbeResult>[];
    for (final role in roles) {
      final who = roleLabel(role);
      try {
        final session = await _controller
            .buildClient(s.apiUrl, s.tokenFor(role))
            .me();
        results.add(
          _ProbeResult(
            '$who: el servidor respondió con el rol ${roleLabel(session.role)}.',
            ok: true,
          ),
        );
      } on ApiException catch (e) {
        results.add(_ProbeResult('$who: ${e.message}', ok: false));
      } catch (_) {
        results.add(_ProbeResult('$who: error inesperado.', ok: false));
      }
    }
    if (!mounted) return;
    setState(() {
      _results = results;
      _busy = false;
    });
  }

  Widget _tokenField({
    required String role,
    required TextEditingController controller,
    required bool visible,
    required VoidCallback onToggle,
  }) {
    final who = roleLabel(role);
    return TextFormField(
      controller: controller,
      obscureText: !visible,
      enableSuggestions: false,
      autocorrect: false,
      keyboardType: TextInputType.visiblePassword,
      validator: validateToken,
      decoration: InputDecoration(
        labelText: 'Token del $who',
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          tooltip: visible
              ? 'Ocultar token del $who'
              : 'Mostrar token del $who',
          icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
          onPressed: onToggle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _url,
                keyboardType: TextInputType.url,
                autocorrect: false,
                validator: validateApiUrl,
                decoration: const InputDecoration(
                  labelText: 'URL del servidor',
                  helperText: 'Ejemplo: http://10.0.2.2:8080 (emulador)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              _tokenField(
                role: 'owner',
                controller: _owner,
                visible: _showOwner,
                onToggle: () => setState(() => _showOwner = !_showOwner),
              ),
              const SizedBox(height: 16),
              _tokenField(
                role: 'accountant',
                controller: _accountant,
                visible: _showAccountant,
                onToggle: () =>
                    setState(() => _showAccountant = !_showAccountant),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Guardar'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _probe,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.wifi_tethering),
                label: const Text('Probar conexión'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : _reset,
                child: const Text('Restablecer valores de compilación'),
              ),
              if (_results != null) ...[
                const SizedBox(height: 12),
                for (final r in _results!)
                  Card(
                    color: r.ok
                        ? Colors.green.shade50
                        : theme.colorScheme.errorContainer,
                    child: ListTile(
                      leading: Icon(
                        r.ok ? Icons.check_circle : Icons.error_outline,
                        color: r.ok
                            ? Colors.green.shade700
                            : theme.colorScheme.onErrorContainer,
                      ),
                      title: Text(r.message),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
