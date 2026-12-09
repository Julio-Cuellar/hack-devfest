import 'package:boveda_proto/auth_validators.dart';
import 'package:flutter_test/flutter_test.dart';

const _badEmail = 'Escribe un correo válido.';
const _short = 'La contraseña debe tener al menos 10 caracteres.';
const _long = 'La contraseña no puede pasar de 72 bytes.';
const _mix = 'La contraseña debe incluir letras y números.';
const _isEmail = 'La contraseña no puede ser tu correo.';
const _badName = 'El nombre debe tener entre 2 y 80 caracteres.';

void main() {
  group('validateEmail', () {
    test('acepta correos con forma algo@dominio.tld', () {
      expect(validateEmail('ana@empresa.mx'), isNull);
      expect(validateEmail('  ana.perez+x@sub.empresa.com.mx '), isNull);
    });

    test('rechaza vacío, nulo y sin forma válida', () {
      for (final v in [
        null,
        '',
        '   ',
        'ana',
        'ana@',
        '@empresa.mx',
        'ana@empresa',
        'ana@@empresa.mx',
        'ana @empresa.mx',
        'ana@empre sa.mx',
        'ana@empresa.',
        'ana@.mx',
      ]) {
        expect(validateEmail(v), _badEmail, reason: 'entrada: "$v"');
      }
    });

    test('rechaza más de 254 caracteres', () {
      final local = 'a' * 250;
      expect(validateEmail('$local@e.mx'), _badEmail);
      final ok = '${'a' * 244}@e.mx'; // 250
      expect(ok.length, lessThanOrEqualTo(254));
      expect(validateEmail(ok), isNull);
    });
  });

  group('passwordProblems', () {
    test('vacía es válida cuando cumple todo', () {
      expect(passwordProblems('Clave-segura-2026'), isEmpty);
      expect(
        passwordProblems('Clave-segura-2026', email: 'ana@empresa.mx'),
        isEmpty,
      );
    });

    test('contraseña vacía incumple longitud y letras/números', () {
      expect(passwordProblems(''), [_short, _mix]);
    });

    test('mínimo 10 caracteres', () {
      expect(passwordProblems('abc12345'), [_short]);
      expect(passwordProblems('abcde12345'), isEmpty);
      expect(passwordProblems('abcd12345'), [_short]);
    });

    test('máximo 72 bytes UTF-8', () {
      expect(passwordProblems('a1${'x' * 70}'), isEmpty); // 72 bytes
      expect(passwordProblems('a1${'x' * 71}'), [_long]); // 73 bytes
      // 40 caracteres pero 80 bytes: la longitud se mide en bytes.
      expect(passwordProblems('${'ñ' * 39}1'), [_long]);
    });

    test('requiere letras y números', () {
      expect(passwordProblems('abcdefghijkl'), [_mix]);
      expect(passwordProblems('1234567890'), [_mix]);
      expect(passwordProblems('----------'), [_mix]);
      expect(passwordProblems('ñandú-12345'), isEmpty);
    });

    test('no puede ser igual al correo sin distinguir mayúsculas', () {
      expect(passwordProblems('Ana2026xyz', email: 'ana2026xyz'), [_isEmail]);
      expect(passwordProblems('ANA2026XYZ', email: ' ana2026xyz '), [_isEmail]);
      expect(passwordProblems('Ana2026xyz', email: ''), isEmpty);
      expect(passwordProblems('Ana2026xyz', email: 'otro@x.mx'), isEmpty);
    });

    test('combina varios problemas en el orden de la tabla', () {
      expect(passwordProblems('abc'), [_short, _mix]);
      expect(passwordProblems('12345', email: '12345'), [
        _short,
        _mix,
        _isEmail,
      ]);
    });
  });

  group('validateDisplayName', () {
    test('acepta de 2 a 80 caracteres tras recortar', () {
      expect(validateDisplayName('Al'), isNull);
      expect(validateDisplayName('  Ana Pérez  '), isNull);
      expect(validateDisplayName('a' * 80), isNull);
    });

    test('rechaza nulo, vacío, 1 carácter y más de 80', () {
      for (final v in [null, '', '   ', 'A', '  A  ', 'a' * 81]) {
        expect(validateDisplayName(v), _badName, reason: 'entrada: "$v"');
      }
    });
  });
}
