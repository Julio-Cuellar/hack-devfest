import 'package:flutter/material.dart';

import '../api_client.dart';
import '../auth_validators.dart';
import '../models.dart';
import 'register_screen.dart';

/// Aviso genérico para errores que no vienen del servidor: nunca incluye
/// detalles de la excepción ni datos del formulario.
const authGenericErrorMessage =
    'No se pudo completar la operación. Intenta de nuevo.';

/// Aviso visible (y anunciado por lectores de pantalla) con un error general.
class AuthErrorBanner extends StatelessWidget {
  const AuthErrorBanner(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Card(
        color: scheme.errorContainer,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: scheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón de mostrar/ocultar contraseña (destino táctil de 48 dp).
class PasswordVisibilityButton extends StatelessWidget {
  const PasswordVisibilityButton({
    super.key,
    required this.visible,
    required this.onPressed,
  });

  final bool visible;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: visible ? 'Ocultar contraseña' : 'Mostrar contraseña',
    icon: Icon(
      visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
    onPressed: onPressed,
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.api,
    required this.onAuthenticated,
    this.onDemo,
  });

  final ApiClient api;
  final void Function(AuthSession) onAuthenticated;
  final VoidCallback? onDemo;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  Map<String, String> _fieldErrors = {};
  String? _error;
  bool _sending = false;
  bool _showPassword = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  void _clearFieldError(String field) {
    if (_fieldErrors.containsKey(field)) {
      setState(() => _fieldErrors = {..._fieldErrors}..remove(field));
    }
  }

  Future<void> _submit() async {
    if (_sending) return;
    final errors = <String, String>{};
    final emailError = validateEmail(_email.text);
    if (emailError != null) errors['email'] = emailError;
    if (_password.text.isEmpty) errors['password'] = 'Escribe tu contraseña.';
    if (errors.isNotEmpty) {
      setState(() {
        _fieldErrors = errors;
        _error = null;
      });
      (errors.containsKey('email') ? _emailFocus : _passwordFocus)
          .requestFocus();
      return;
    }
    // El guardián se activa antes de cualquier await: un segundo toque
    // llega aquí con _sending ya en true.
    setState(() {
      _sending = true;
      _error = null;
      _fieldErrors = {};
    });
    try {
      final session = await widget.api.login(
        email: _email.text.trim(),
        password: _password.text,
      );
      // La pantalla se reemplazará desde fuera; no se libera el guardián.
      widget.onAuthenticated(session);
    } on ApiException catch (e) {
      if (!mounted) return;
      final known = {'email', 'password'};
      final fields = {
        for (final entry in e.fields.entries)
          if (known.contains(entry.key)) entry.key: entry.value,
      };
      setState(() {
        _sending = false;
        _fieldErrors = fields;
        _error = fields.isEmpty || fields.length < e.fields.length
            ? e.message
            : null;
        if (e.statusCode == 401) _password.clear();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = authGenericErrorMessage;
      });
    }
  }

  void _openRegister() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(
          api: widget.api,
          onAuthenticated: widget.onAuthenticated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                const SizedBox(height: 16),
                ExcludeSemantics(
                  child: Icon(
                    Icons.shield_outlined,
                    size: 48,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  header: true,
                  child: Text(
                    'Bóveda PyME',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Inicia sesión para continuar',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  AuthErrorBanner(_error!),
                  const SizedBox(height: 16),
                ],
                AutofillGroup(
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _email,
                        focusNode: _emailFocus,
                        enabled: !_sending,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        enableSuggestions: false,
                        onChanged: (_) => _clearFieldError('email'),
                        onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                        decoration: InputDecoration(
                          labelText: 'Correo electrónico',
                          border: const OutlineInputBorder(),
                          errorText: _fieldErrors['email'],
                          errorMaxLines: 3,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        focusNode: _passwordFocus,
                        enabled: !_sending,
                        obscureText: !_showPassword,
                        keyboardType: TextInputType.visiblePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        autocorrect: false,
                        enableSuggestions: false,
                        onChanged: (_) => _clearFieldError('password'),
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          border: const OutlineInputBorder(),
                          errorText: _fieldErrors['password'],
                          errorMaxLines: 3,
                          suffixIcon: PasswordVisibilityButton(
                            visible: _showPassword,
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Semantics(
                  button: true,
                  label: _sending ? 'Entrando…' : 'Entrar',
                  excludeSemantics: true,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _sending ? null : _submit,
                    child: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Entrar'),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _sending ? null : _openRegister,
                  child: const Text('Crear cuenta'),
                ),
                if (widget.onDemo != null) ...[
                  const SizedBox(height: 4),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _sending ? null : widget.onDemo,
                    child: const Text('Entrar en modo demostración'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
