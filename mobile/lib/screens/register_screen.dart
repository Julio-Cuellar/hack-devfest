import 'package:flutter/material.dart';

import '../api_client.dart';
import '../auth_validators.dart';
import '../models.dart';
import 'login_screen.dart'
    show AuthErrorBanner, PasswordVisibilityButton, authGenericErrorMessage;

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.api,
    required this.onAuthenticated,
  });

  final ApiClient api;
  final void Function(AuthSession) onAuthenticated;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _inviteCode = TextEditingController();
  final _inviteFocus = FocusNode();
  // 'create': crear mi empresa (dueño); 'join': unirme con un código.
  String _mode = 'create';
  Map<String, String> _fieldErrors = {};
  String? _error;
  bool _sending = false;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    // Las reglas de contraseña dependen también del correo.
    _password.addListener(_refresh);
    _email.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _password.removeListener(_refresh);
    _email.removeListener(_refresh);
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _inviteCode.dispose();
    _inviteFocus.dispose();
    _nameFocus.dispose();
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
    final nameError = validateDisplayName(_name.text);
    if (nameError != null) errors['displayName'] = nameError;
    final emailError = validateEmail(_email.text);
    if (emailError != null) errors['email'] = emailError;
    final problems = passwordProblems(_password.text, email: _email.text);
    if (problems.isNotEmpty) errors['password'] = problems.first;
    if (_joining && _inviteCode.text.trim().isEmpty) {
      errors['inviteCode'] = 'Escribe tu código de invitación.';
    }
    if (errors.isNotEmpty) {
      setState(() {
        _fieldErrors = errors;
        _error = null;
      });
      final first = [
        ('displayName', _nameFocus),
        ('email', _emailFocus),
        ('password', _passwordFocus),
        ('inviteCode', _inviteFocus),
      ].firstWhere((e) => errors.containsKey(e.$1));
      first.$2.requestFocus();
      return;
    }
    // El guardián se activa antes de cualquier await.
    setState(() {
      _sending = true;
      _error = null;
      _fieldErrors = {};
    });
    try {
      final session = await widget.api.register(
        email: _email.text.trim(),
        password: _password.text,
        displayName: _name.text.trim(),
        // El código nunca se escribe en avisos ni se envía al crear empresa.
        inviteCode: _joining ? _inviteCode.text.trim() : null,
      );
      widget.onAuthenticated(session);
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      final known = {
        'displayName',
        'email',
        'password',
        if (_joining) 'inviteCode',
      };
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
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = authGenericErrorMessage;
      });
    }
  }

  bool get _joining => _mode == 'join';

  InputDecoration _decoration(String label, String field, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        errorText: _fieldErrors[field],
        errorMaxLines: 3,
        suffixIcon: suffix,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final problems = passwordProblems(_password.text, email: _email.text);
    final hasPassword = _password.text.isNotEmpty;
    bool met(String message) => hasPassword && !problems.contains(message);
    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (_error != null) ...[
                  AuthErrorBanner(_error!),
                  const SizedBox(height: 16),
                ],
                AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _name,
                        focusNode: _nameFocus,
                        enabled: !_sending,
                        keyboardType: TextInputType.name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.name],
                        onChanged: (_) => _clearFieldError('displayName'),
                        onFieldSubmitted: (_) => _emailFocus.requestFocus(),
                        decoration: _decoration('Nombre', 'displayName'),
                      ),
                      const SizedBox(height: 16),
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
                        decoration: _decoration('Correo electrónico', 'email'),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        '¿Cómo quieres empezar?',
                        style: theme.textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<String>(
                        style: SegmentedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: 'create',
                            label: Text(
                              'Crear mi empresa',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          ButtonSegment(
                            value: 'join',
                            label: Text(
                              'Unirme con un código',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                        selected: {_mode},
                        onSelectionChanged: _sending
                            ? null
                            : (s) => setState(() {
                                _mode = s.first;
                                _fieldErrors = {..._fieldErrors}
                                  ..remove('inviteCode');
                              }),
                      ),
                      if (_joining) ...[
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _inviteCode,
                          focusNode: _inviteFocus,
                          enabled: !_sending,
                          keyboardType: TextInputType.visiblePassword,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          enableSuggestions: false,
                          onChanged: (_) => _clearFieldError('inviteCode'),
                          onFieldSubmitted: (_) =>
                              _passwordFocus.requestFocus(),
                          decoration: _decoration(
                            'Código de invitación',
                            'inviteCode',
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Usa el correo al que te llegó la invitación.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        focusNode: _passwordFocus,
                        enabled: !_sending,
                        obscureText: !_showPassword,
                        keyboardType: TextInputType.visiblePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.newPassword],
                        autocorrect: false,
                        enableSuggestions: false,
                        onChanged: (_) => _clearFieldError('password'),
                        onFieldSubmitted: (_) => _submit(),
                        decoration: _decoration(
                          'Contraseña',
                          'password',
                          suffix: PasswordVisibilityButton(
                            visible: _showPassword,
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _Rule('Al menos 10 caracteres', met(passwordTooShortMessage)),
                _Rule('Máximo 72 bytes', met(passwordTooLongMessage)),
                _Rule('Letras y números', met(passwordMixMessage)),
                _Rule('Distinta de tu correo', met(passwordIsEmailMessage)),
                const SizedBox(height: 20),
                Semantics(
                  button: true,
                  label: _sending
                      ? 'Creando cuenta…'
                      : (_joining ? 'Unirme al equipo' : 'Crear cuenta'),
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
                        : Text(_joining ? 'Unirme al equipo' : 'Crear cuenta'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Regla de contraseña con icono de cumplida/pendiente y etiqueta accesible.
class _Rule extends StatelessWidget {
  const _Rule(this.text, this.met);

  final String text;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = met ? Colors.green.shade700 : scheme.onSurfaceVariant;
    return Semantics(
      label: '${met ? 'Cumplida' : 'Pendiente'}: $text',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(
              met ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 18,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
