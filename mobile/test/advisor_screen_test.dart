import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/advisor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

const _privacy =
    'No guardamos fotos ni conversaciones. '
    'Esto es información, no una recomendación de contratar.';

class _Call {
  _Call(this.messages, this.image, this.form);
  final List<String> messages;
  final AdvisorImage? image;
  final AdvisorForm? form;
}

class FakeApi extends Fake implements ApiClient {
  AdvisorStatus status = const AdvisorStatus(
    status: 'connected',
    llm: true,
    label: 'Asesor conectado',
  );
  ApiException? statusError;
  final calls = <_Call>[];
  final replies = <Object>[]; // AdvisorReply o ApiException
  Completer<AdvisorReply>? gate;

  @override
  Future<AdvisorStatus> advisorStatus() async {
    final e = statusError;
    if (e != null) throw e;
    return status;
  }

  @override
  Future<AdvisorReply> advise({
    List<String> messages = const [],
    AdvisorImage? image,
    AdvisorForm? form,
  }) {
    calls.add(_Call(List.of(messages), image, form));
    final g = gate;
    if (g != null) return g.future;
    final next = replies.isEmpty
        ? const AdvisorReply(
            action: 'answer',
            text: '🟢 Todo en orden.',
            semaphore: 'green',
            kind: 'unknown',
          )
        : replies.removeAt(0);
    if (next is ApiException) return Future.error(next);
    return Future.value(next as AdvisorReply);
  }
}

const _session = Session(
  role: 'owner',
  permissions: Permissions(
    createOrder: false,
    rejectOrder: true,
    requestReview: true,
  ),
);

// PNG de 1x1 píxel.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _PickerLog {
  final sources = <ImageSource>[];
}

Future<void> _show(
  WidgetTester tester,
  FakeApi api, {
  Future<XFile?> Function(ImageSource)? pick,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: AdvisorScreen(api: api, session: _session, photoPicker: pick),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _input => find.byKey(const ValueKey('advisor-input'));
Finder _icon(String tooltip) => find.ancestor(
  of: find.byTooltip(tooltip),
  matching: find.byType(IconButton),
);

Finder get _send => _icon('Enviar');

Future<void> _say(WidgetTester tester, String text) async {
  await tester.enterText(_input, text);
  await tester.pump();
  await tester.tap(_send);
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester, Finder f) =>
    tester.widget<IconButton>(f).onPressed != null;

void main() {
  group('estado', () {
    testWidgets('conectado con modelo: foto y texto libre habilitados', (
      tester,
    ) async {
      await _show(tester, FakeApi());
      expect(find.text('Asesor de créditos'), findsOneWidget);
      expect(find.text('Asesor conectado'), findsOneWidget);
      expect(find.text(_privacy), findsOneWidget);
      expect(tester.widget<TextField>(_input).enabled, isTrue);
      expect(_enabled(tester, _icon('Adjuntar foto')), isTrue);
      expect(
        find.text('Sin modelo de IA: usa los formularios guiados.'),
        findsNothing,
      );
    });

    testWidgets(
      'sin modelo: nota, foto y texto deshabilitados, formularios sí',
      (tester) async {
        final api = FakeApi()
          ..status = const AdvisorStatus(
            status: 'connected',
            llm: false,
            label: 'Asesor sin modelo de IA: solo formulario guiado',
          );
        await _show(tester, api);
        expect(
          find.text('Asesor sin modelo de IA: solo formulario guiado'),
          findsOneWidget,
        );
        expect(
          find.text('Sin modelo de IA: usa los formularios guiados.'),
          findsOneWidget,
        );
        expect(find.text(_privacy), findsOneWidget);
        expect(tester.widget<TextField>(_input).enabled, isFalse);
        expect(_enabled(tester, _icon('Adjuntar foto')), isFalse);
        await tester.tap(find.text('Revisar compra en abonos'));
        await tester.pumpAndSettle();
        expect(find.text('Enviar al asesor'), findsOneWidget);
      },
    );

    testWidgets('si el estado falla muestra el mensaje y el aviso', (
      tester,
    ) async {
      final api = FakeApi()
        ..statusError = const ApiException(
          statusCode: 0,
          code: 'network_error',
          message: 'No se pudo conectar',
        );
      await _show(tester, api);
      expect(
        find.text('Asesor no disponible: No se pudo conectar'),
        findsOneWidget,
      );
      expect(find.text(_privacy), findsOneWidget);
    });
  });

  group('formularios', () {
    testWidgets('tienda válida llama a advise con form y sin messages', (
      tester,
    ) async {
      final api = FakeApi()
        ..replies.add(
          const AdvisorReply(
            action: 'answer',
            text: '🔴 En abonos, esta TV te cuesta \$15,496.',
            semaphore: 'red',
            kind: 'tienda',
          ),
        );
      await _show(tester, api);
      await tester.tap(find.text('Revisar compra en abonos'));
      await tester.pumpAndSettle();
      Future<void> type(String label, String text) async {
        final f = find.widgetWithText(TextFormField, label);
        await tester.ensureVisible(f);
        await tester.enterText(f, text);
      }

      await type('Precio de contado', '7999.00');
      await type('Abono', '149.00');
      await type('Número de pagos', '104');
      final send = find.text('Enviar al asesor');
      await tester.ensureVisible(send);
      await tester.pumpAndSettle();
      await tester.tap(send);
      await tester.pumpAndSettle();

      expect(api.calls, hasLength(1));
      expect(api.calls.single.messages, isEmpty);
      expect(api.calls.single.image, isNull);
      expect(api.calls.single.form!.json['kind'], 'tienda');
      expect(api.calls.single.form!.json['numberOfPayments'], 104);
      expect(find.textContaining('esta TV te cuesta'), findsOneWidget);
    });

    testWidgets('Me presionan por un cobro envía el formulario de cobranza', (
      tester,
    ) async {
      final api = FakeApi();
      await _show(tester, api);
      await tester.tap(find.text('Me presionan por un cobro'));
      await tester.pumpAndSettle();
      expect(api.calls.single.form!.json, {'kind': 'cobranza'});
      expect(api.calls.single.messages, isEmpty);
    });
  });

  group('chat', () {
    testWidgets('respuesta answer con semáforo y avisos discretos', (
      tester,
    ) async {
      final api = FakeApi()
        ..replies.add(
          const AdvisorReply(
            action: 'answer',
            text: '🔴 Te depositan menos de lo que debes pagar.',
            semaphore: 'red',
            kind: 'prestamo',
            warnings: ['cetes_respaldo:x'],
          ),
        );
      await _show(tester, api);
      await _say(tester, 'Me ofrecen 3000 y depositan 2100');
      expect(find.text('Me ofrecen 3000 y depositan 2100'), findsOneWidget);
      expect(
        find.text('🔴 Te depositan menos de lo que debes pagar.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('semaphore-red')), findsOneWidget);
      expect(find.textContaining('cetes_respaldo:x'), findsOneWidget);
    });

    testWidgets('semáforo gris/amarillo/verde usan franjas propias', (
      tester,
    ) async {
      final api = FakeApi()
        ..replies.addAll([
          const AdvisorReply(
            action: 'answer',
            text: 'a',
            semaphore: 'yellow',
            kind: 'unknown',
          ),
          const AdvisorReply(
            action: 'answer',
            text: 'b',
            semaphore: 'gray',
            kind: 'unknown',
          ),
        ]);
      await _show(tester, api);
      await _say(tester, 'uno');
      await _say(tester, 'dos');
      expect(find.byKey(const ValueKey('semaphore-yellow')), findsOneWidget);
      expect(find.byKey(const ValueKey('semaphore-gray')), findsOneWidget);
    });

    testWidgets('clarify conserva el contexto y answer lo reinicia', (
      tester,
    ) async {
      final api = FakeApi()
        ..replies.addAll([
          const AdvisorReply(
            action: 'clarify',
            text: '¿A cuántos días es el plazo?',
            kind: 'unknown',
          ),
          const AdvisorReply(
            action: 'answer',
            text: '🟡 Revisa el costo total.',
            semaphore: 'yellow',
            kind: 'prestamo',
          ),
        ]);
      await _show(tester, api);
      await _say(tester, 'Me ofrecen un préstamo');
      expect(find.text('¿A cuántos días es el plazo?'), findsOneWidget);
      await _say(tester, 'A 7 días');
      expect(api.calls[0].messages, ['Me ofrecen un préstamo']);
      expect(api.calls[1].messages, ['Me ofrecen un préstamo', 'A 7 días']);
      await _say(tester, 'Otro caso');
      expect(api.calls[2].messages, ['Otro caso']);
    });

    testWidgets('503 se muestra como burbuja y el chat sigue usable', (
      tester,
    ) async {
      final api = FakeApi()
        ..replies.add(
          const ApiException(
            statusCode: 503,
            code: 'advisor_not_connected',
            message: 'Asesor pendiente de conexión',
          ),
        );
      await _show(tester, api);
      await _say(tester, 'hola');
      expect(find.text('Asesor pendiente de conexión'), findsOneWidget);
      expect(find.text('hola'), findsOneWidget);
      expect(_enabled(tester, _send), isFalse); // campo vacío
      await _say(tester, 'otra vez');
      expect(api.calls, hasLength(2));
      expect(find.text('🟢 Todo en orden.'), findsOneWidget);
    });

    testWidgets('doble toque en enviar hace una sola llamada', (tester) async {
      final api = FakeApi()..gate = Completer<AdvisorReply>();
      await _show(tester, api);
      await tester.enterText(_input, 'hola');
      await tester.pump();
      await tester.tap(_send);
      await tester.tap(_send);
      await tester.pump();
      expect(api.calls, hasLength(1));
      expect(find.text('Pensando…'), findsOneWidget);
      expect(_enabled(tester, _send), isFalse);
      api.gate!.complete(
        const AdvisorReply(
          action: 'answer',
          text: 'listo',
          semaphore: null,
          kind: 'unknown',
        ),
      );
      await tester.pumpAndSettle();
      expect(api.calls, hasLength(1));
      expect(find.text('Pensando…'), findsNothing);
      expect(find.text('listo'), findsOneWidget);
    });

    testWidgets('Nueva consulta vacía el chat y el contexto', (tester) async {
      final api = FakeApi()
        ..replies.add(
          const AdvisorReply(
            action: 'clarify',
            text: '¿Cuánto es?',
            kind: 'unknown',
          ),
        );
      await _show(tester, api);
      await _say(tester, 'primero');
      expect(find.text('¿Cuánto es?'), findsOneWidget);
      await tester.tap(find.byTooltip('Nueva consulta'));
      await tester.pumpAndSettle();
      expect(find.text('primero'), findsNothing);
      expect(find.text('¿Cuánto es?'), findsNothing);
      await _say(tester, 'segundo');
      expect(api.calls.last.messages, ['segundo']);
    });
  });

  group('foto', () {
    Future<void> attach(WidgetTester tester, String option) async {
      await tester.tap(find.byTooltip('Adjuntar foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(option));
      await tester.pumpAndSettle();
    }

    testWidgets('envía base64 con mediaType por extensión y miniatura', (
      tester,
    ) async {
      final log = _PickerLog();
      final api = FakeApi();
      await _show(
        tester,
        api,
        pick: (source) async {
          log.sources.add(source);
          return XFile.fromData(_png, name: 'captura.PNG');
        },
      );
      await attach(tester, 'Elegir de la galería');
      expect(log.sources, [ImageSource.gallery]);
      final call = api.calls.single;
      expect(call.image!.mediaType, 'image/png');
      expect(call.image!.dataBase64, base64Encode(_png));
      expect(find.byKey(const ValueKey('photo-thumbnail')), findsOneWidget);
    });

    testWidgets('la cámara pide ImageSource.camera y jpg es image/jpeg', (
      tester,
    ) async {
      final log = _PickerLog();
      final api = FakeApi();
      await _show(
        tester,
        api,
        pick: (source) async {
          log.sources.add(source);
          // Firma JPEG (FF D8 FF) con relleno; sin ruta, el tipo sale de la firma.
          return XFile.fromData(
            Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, ...List.filled(32, 0)]),
            name: 'foto.jpg',
          );
        },
      );
      await attach(tester, 'Tomar foto');
      expect(log.sources, [ImageSource.camera]);
      expect(api.calls.single.image!.mediaType, 'image/jpeg');
    });

    testWidgets('más de 4 MiB: mensaje y no se envía', (tester) async {
      final api = FakeApi();
      await _show(
        tester,
        api,
        pick: (_) async =>
            XFile.fromData(Uint8List(4 * 1024 * 1024 + 1), name: 'grande.jpg'),
      );
      await attach(tester, 'Elegir de la galería');
      expect(
        find.textContaining('La foto es demasiado grande'),
        findsOneWidget,
      );
      expect(api.calls, isEmpty);
    });

    testWidgets('cancelar el selector no envía nada', (tester) async {
      final api = FakeApi();
      await _show(tester, api, pick: (_) async => null);
      await attach(tester, 'Elegir de la galería');
      expect(api.calls, isEmpty);
    });
  });
}
