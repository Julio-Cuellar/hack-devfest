import 'dart:convert';

/// Validadores de login y registro. Reflejan la sección 1 del contrato
/// (`docs/integracion/contrato-login-registro.md`) con los mismos mensajes del
/// servidor; el servidor sigue siendo quien decide.

const emailInvalidMessage = 'Escribe un correo válido.';
const passwordTooShortMessage =
    'La contraseña debe tener al menos 10 caracteres.';
const passwordTooLongMessage = 'La contraseña no puede pasar de 72 bytes.';
const passwordMixMessage = 'La contraseña debe incluir letras y números.';
const passwordIsEmailMessage = 'La contraseña no puede ser tu correo.';
const displayNameInvalidMessage =
    'El nombre debe tener entre 2 y 80 caracteres.';

final _emailShape = RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$');
final _letter = RegExp(r'\p{L}', unicode: true);
final _digit = RegExp(r'\p{Nd}', unicode: true);

/// `null` si el correo (recortado) tiene la forma `algo@dominio.tld`, sin
/// espacios y de 254 caracteres como máximo.
String? validateEmail(String? v) {
  final email = (v ?? '').trim();
  if (email.isEmpty || email.length > 254 || !_emailShape.hasMatch(email)) {
    return emailInvalidMessage;
  }
  return null;
}

/// Mensajes de las reglas de contraseña incumplidas, en el orden de la tabla
/// del contrato. Lista vacía = contraseña válida. Nunca incluye la contraseña.
List<String> passwordProblems(String password, {String email = ''}) {
  final problems = <String>[];
  if (password.runes.length < 10) problems.add(passwordTooShortMessage);
  if (utf8.encode(password).length > 72) problems.add(passwordTooLongMessage);
  if (!_letter.hasMatch(password) || !_digit.hasMatch(password)) {
    problems.add(passwordMixMessage);
  }
  final mail = email.trim();
  if (mail.isNotEmpty && password.toLowerCase() == mail.toLowerCase()) {
    problems.add(passwordIsEmailMessage);
  }
  return problems;
}

/// `null` si el nombre, ya recortado, tiene entre 2 y 80 caracteres.
String? validateDisplayName(String? v) {
  final length = (v ?? '').trim().runes.length;
  if (length < 2 || length > 80) return displayNameInvalidMessage;
  return null;
}
