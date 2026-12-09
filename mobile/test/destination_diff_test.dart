import 'package:boveda_proto/widgets/destination_diff.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = '0xfB6916095ca1df60bB79Ce92cE3Ea74c37c5d359';

Future<void> _pump(
  WidgetTester tester,
  String expected,
  String actual, {
  String? expectedLabel,
  String? actualLabel,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: DestinationDiff(
            expected: expected,
            actual: actual,
            expectedLabel: expectedLabel ?? 'Destino registrado',
            actualLabel: actualLabel ?? 'Destino solicitado',
          ),
        ),
      ),
    ),
  );
}

/// Texto de los caracteres resaltados (fondo + negrita) de la línea [line].
String _highlighted(WidgetTester tester, int line) {
  final text = tester.widget<SelectableText>(
    find.byType(SelectableText).at(line),
  );
  final buffer = StringBuffer();
  void walk(InlineSpan span) {
    if (span is TextSpan) {
      final s = span.style;
      if (span.text != null &&
          s != null &&
          s.backgroundColor != null &&
          s.fontWeight == FontWeight.bold) {
        buffer.write(span.text);
      }
      span.children?.forEach(walk);
    }
  }

  walk(text.textSpan!);
  return buffer.toString();
}

String _plain(WidgetTester tester, int line) {
  final text = tester.widget<SelectableText>(
    find.byType(SelectableText).at(line),
  );
  return text.textSpan!.toPlainText();
}

void main() {
  testWidgets('iguales: dice Coinciden y no resalta nada', (tester) async {
    await _pump(tester, _a, _a);
    expect(find.text('Coinciden'), findsOneWidget);
    expect(find.textContaining('distintos'), findsNothing);
    expect(_highlighted(tester, 0), '');
    expect(_highlighted(tester, 1), '');
    expect(_plain(tester, 0), _a);
    expect(_plain(tester, 1), _a);
    expect(find.text('Destino registrado'), findsOneWidget);
    expect(find.text('Destino solicitado'), findsOneWidget);
  });

  testWidgets('difiere un carácter (el último): lo resalta y cuenta 1', (
    tester,
  ) async {
    final altered = '${_a.substring(0, _a.length - 1)}8';
    await _pump(tester, _a, altered);
    expect(find.text('1 carácter distinto'), findsOneWidget);
    expect(_highlighted(tester, 0), '9');
    expect(_highlighted(tester, 1), '8');
    expect(_plain(tester, 1), altered);
  });

  testWidgets('longitudes distintas: los sobrantes cuentan como distintos', (
    tester,
  ) async {
    await _pump(tester, 'abcd', 'abcdef');
    expect(find.text('2 caracteres distintos'), findsOneWidget);
    expect(_highlighted(tester, 0), '');
    expect(_highlighted(tester, 1), 'ef');
  });

  testWidgets('longitud distinta con carácter cambiado a la mitad', (
    tester,
  ) async {
    await _pump(tester, 'abcdef', 'abXd');
    // c/X difieren y «ef» sobran en la primera.
    expect(find.text('3 caracteres distintos'), findsOneWidget);
    expect(_highlighted(tester, 0), 'cef');
    expect(_highlighted(tester, 1), 'X');
  });

  testWidgets('distinta capitalización pero igual: Coinciden', (tester) async {
    await _pump(tester, _a, _a.toUpperCase().replaceFirst('0X', '0x'));
    expect(find.text('Coinciden'), findsOneWidget);
    expect(_highlighted(tester, 0), '');
    expect(_highlighted(tester, 1), '');
  });

  testWidgets('cadenas vacías: Coinciden y no falla', (tester) async {
    await _pump(tester, '', '');
    expect(find.text('Coinciden'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('una vacía y otra no: todo cuenta como distinto', (tester) async {
    await _pump(tester, '', 'abc');
    expect(find.text('3 caracteres distintos'), findsOneWidget);
    expect(_highlighted(tester, 1), 'abc');
  });

  testWidgets('etiquetas personalizadas', (tester) async {
    await _pump(
      tester,
      'a',
      'b',
      expectedLabel: 'Cuenta registrada',
      actualLabel: 'Cuenta propuesta',
    );
    expect(find.text('Cuenta registrada'), findsOneWidget);
    expect(find.text('Cuenta propuesta'), findsOneWidget);
  });

  testWidgets('fuente monoespaciada y texto seleccionable', (tester) async {
    await _pump(tester, _a, _a);
    final lines = tester.widgetList<SelectableText>(
      find.byType(SelectableText),
    );
    expect(lines.length, 2);
    for (final l in lines) {
      expect(l.style?.fontFamily, 'monospace');
    }
  });

  testWidgets('semántica con el resumen para lectores de pantalla', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _a, '${_a.substring(0, _a.length - 1)}8');
    expect(find.bySemanticsLabel(RegExp('1 carácter distinto')), findsWidgets);
    handle.dispose();
  });

  testWidgets('a 360 dp no hay desbordamiento y hay scroll horizontal', (
    tester,
  ) async {
    await _pump(tester, _a * 3, '${_a * 3}x');
    expect(tester.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsWidgets);
  });
}
