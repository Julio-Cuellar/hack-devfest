import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/widgets/advisor_forms.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Abre la hoja desde un botón y guarda lo que devuelve.
class _Host {
  AdvisorForm? result;
  bool closed = false;
}

Future<_Host> _open(
  WidgetTester tester,
  Widget sheet, {
  double height = 640,
}) async {
  tester.view.physicalSize = Size(360, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final host = _Host();
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () async {
                host.result = await showModalBottomSheet<AdvisorForm>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => sheet,
                );
                host.closed = true;
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return host;
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

Future<void> _type(WidgetTester tester, String label, String text) async {
  await tester.ensureVisible(_field(label));
  await tester.enterText(_field(label), text);
}

Future<void> _submit(WidgetTester tester) async {
  final button = find.text('Enviar al asesor');
  // ensureVisible solo si hace falta: dentro de la hoja desplaza todo si ya se ve.
  if (tester.getRect(button).bottom > tester.view.physicalSize.height) {
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
  }
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  group('normalizeAmount', () {
    test('quita símbolo, comas y espacios', () {
      expect(normalizeAmount(r'$1,299.50'), '1299.50');
      expect(normalizeAmount(' 7999 '), '7999');
      expect(normalizeAmount('0.5'), '0.5');
    });

    test('rechaza lo que no es decimal positivo de hasta 2 decimales', () {
      for (final bad in [
        '',
        'abc',
        '-5',
        '12.345',
        '1.',
        '.5',
        '1.2.3',
        r'$',
      ]) {
        expect(normalizeAmount(bad), isNull, reason: bad);
      }
    });
  });

  group('AdvisorStoreFormSheet', () {
    testWidgets('formulario válido devuelve AdvisorForm.store', (tester) async {
      final host = await _open(tester, const AdvisorStoreFormSheet());
      await _type(tester, 'Precio de contado', r'$7,999.00');
      await _type(tester, 'Abono', '149');
      await _type(tester, 'Número de pagos', '104');
      await _submit(tester);
      expect(host.closed, isTrue);
      expect(host.result!.json, {
        'kind': 'tienda',
        'cashPrice': '7999.00',
        'payment': '149',
        'periodicity': 'semanal',
        'numberOfPayments': 104,
      });
    });

    testWidgets('con opcionales y periodicidad mensual', (tester) async {
      final host = await _open(tester, const AdvisorStoreFormSheet());
      await _type(tester, 'Producto (opcional)', 'Televisión');
      await _type(tester, 'Precio de contado', '7999');
      await _type(tester, 'Enganche (opcional)', '0');
      await _type(tester, 'Abono', '149.50');
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mensual').last);
      await tester.pumpAndSettle();
      await _type(tester, 'Número de pagos', '12');
      await _type(tester, 'Comisión inicial (opcional)', r'$100');
      await _type(tester, 'Comisión periódica (opcional)', '10.5');
      await _submit(tester);
      expect(host.result!.json, {
        'kind': 'tienda',
        'product': 'Televisión',
        'cashPrice': '7999',
        'downPayment': '0',
        'payment': '149.50',
        'periodicity': 'mensual',
        'numberOfPayments': 12,
        'initialFee': '100',
        'periodicFee': '10.5',
      });
    });

    testWidgets('lista las cuatro periodicidades', (tester) async {
      await _open(tester, const AdvisorStoreFormSheet());
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      for (final p in ['Semanal', 'Quincenal', 'Mensual', 'Diario']) {
        expect(find.text(p), findsWidgets);
      }
    });

    testWidgets('campos vacíos muestran mensajes y no envían', (tester) async {
      final host = await _open(tester, const AdvisorStoreFormSheet());
      await _submit(tester);
      expect(host.closed, isFalse);
      expect(find.text('Escribe un importe.'), findsNWidgets(2));
      expect(
        find.text('Escribe un número entero mayor que cero.'),
        findsOneWidget,
      );
    });

    testWidgets('importe cero o mal formado y pagos 0', (tester) async {
      final host = await _open(tester, const AdvisorStoreFormSheet());
      await _type(tester, 'Precio de contado', '0');
      await _type(tester, 'Abono', '12.345');
      await _type(tester, 'Enganche (opcional)', 'abc');
      await _type(tester, 'Número de pagos', '0');
      await _submit(tester);
      expect(host.closed, isFalse);
      expect(find.text('El importe debe ser mayor que cero.'), findsOneWidget);
      expect(find.textContaining('Importe no válido'), findsNWidgets(2));
      expect(
        find.text('Escribe un número entero mayor que cero.'),
        findsOneWidget,
      );
    });
  });

  group('AdvisorLoanFormSheet', () {
    Future<void> fillRequired(WidgetTester tester) async {
      await _type(tester, 'Nombre comercial', 'PrestaYa');
      await _type(tester, 'Monto ofrecido', r'$3,000.00');
      await _type(tester, 'Monto depositado', '2100');
      await _type(tester, 'Total a pagar', '3,600');
      await _type(tester, 'Plazo en días', '7');
    }

    testWidgets('formulario válido devuelve AdvisorForm.loan', (tester) async {
      final host = await _open(
        tester,
        const AdvisorLoanFormSheet(),
        height: 1000,
      );
      await fillRequired(tester);
      await _submit(tester);
      expect(host.result!.json, {
        'kind': 'prestamo',
        'lenderName': 'PrestaYa',
        'offeredAmount': '3000.00',
        'depositedAmount': '2100',
        'totalToPay': '3600',
        'termDays': 7,
        'asksAdvance': false,
        'asksContacts': false,
        'asksPhotos': false,
        'pressure': false,
      });
    });

    testWidgets('interruptores y razón social', (tester) async {
      final host = await _open(
        tester,
        const AdvisorLoanFormSheet(),
        height: 1000,
      );
      await fillRequired(tester);
      await _type(tester, 'Razón social (opcional)', 'Prestaciones SA');
      for (final t in [
        'Piden un anticipo',
        'Piden acceso a contactos',
        'Piden fotos o archivos',
        'Presionan con urgencia',
      ]) {
        final tile = find.widgetWithText(SwitchListTile, t);
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      await _submit(tester);
      final json = host.result!.json;
      expect(json['legalName'], 'Prestaciones SA');
      expect(json['asksAdvance'], isTrue);
      expect(json['asksContacts'], isTrue);
      expect(json['asksPhotos'], isTrue);
      expect(json['pressure'], isTrue);
    });

    testWidgets('plazo 0 y campos vacíos no envían', (tester) async {
      final host = await _open(
        tester,
        const AdvisorLoanFormSheet(),
        height: 1000,
      );
      await _type(tester, 'Plazo en días', '0');
      await _submit(tester);
      expect(host.closed, isFalse);
      expect(find.text('Escribe el nombre comercial.'), findsOneWidget);
      expect(find.text('Escribe un importe.'), findsNWidgets(3));
      expect(
        find.text('Escribe un número entero mayor que cero.'),
        findsOneWidget,
      );
    });
  });
}
