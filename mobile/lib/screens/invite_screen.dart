import 'package:flutter/material.dart';

import '../api_client.dart';
import '../auth_validators.dart';
import '../grants.dart';
import '../models.dart';
import '../widgets/permission_picker.dart';
import 'login_screen.dart' show AuthErrorBanner, authGenericErrorMessage;

/// Formulario para invitar a una persona al equipo. Al crear la invitación
/// regresa la [TeamInvitation] con el código, que solo existe en esa respuesta.
class InviteScreen extends StatefulWidget {
  const InviteScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<InviteScreen> createState() => _InviteScreenState();
}

class _InviteScreenState extends State<InviteScreen> {
  final _email = TextEditingController();
  final _emailFocus = FocusNode();
  Set<String> _permissions = {};
  Map<String, String> _fieldErrors = {};
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _email.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  void _clearFieldError(String field) {
    if (_fieldErrors.containsKey(field)) {
      setState(() => _fieldErrors = {..._fieldErrors}..remove(field));
    }
  }

  Future<void> _submit() async {
    if (_sending) return;
    final emailError = validateEmail(_email.text);
    if (emailError != null) {
      setState(() {
        _fieldErrors = {'email': emailError};
        _error = null;
      });
      _emailFocus.requestFocus();
      return;
    }
    // El guardián se activa antes de cualquier await.
    setState(() {
      _sending = true;
      _error = null;
      _fieldErrors = {};
    });
    try {
      final invitation = await widget.api.createInvitation(
        _email.text.trim(),
        Grants.ordered(_permissions),
      );
      if (!mounted) return;
      Navigator.of(context).pop(invitation);
    } on ApiException catch (e) {
      if (!mounted) return;
      const known = {'email', 'permissions'};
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Invitar a una persona')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            // Formulario corto: se construye entero (sin carga perezosa) para
            // que el foco, los errores y los lectores de pantalla lo vean todo.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error != null) ...[
                    AuthErrorBanner(_error!),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _email,
                    focusNode: _emailFocus,
                    enabled: !_sending,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: (_) => _clearFieldError('email'),
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Correo electrónico',
                      helperText: 'Debe registrarse con este mismo correo.',
                      border: const OutlineInputBorder(),
                      errorText: _fieldErrors['email'],
                      errorMaxLines: 3,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text('Permisos', style: theme.textTheme.titleMedium),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Elige qué podrá hacer esta persona. Podrás cambiarlo '
                    'después.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  PermissionPicker(
                    selected: _permissions,
                    enabled: !_sending,
                    errorText: _fieldErrors['permissions'],
                    onChanged: (v) {
                      _clearFieldError('permissions');
                      setState(() => _permissions = v);
                    },
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    button: true,
                    label: _sending
                        ? 'Creando invitación…'
                        : 'Crear invitación',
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
                          : const Text('Crear invitación'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
