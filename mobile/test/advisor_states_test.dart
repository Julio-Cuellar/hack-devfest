// Los tres estados de GET /api/advisor/status (sin conexión, conectado sin
// modelo, conectado con modelo) y el reintento cuando el envío da 503.
import 'package:boveda_proto/api_client.dart';
import 'package:boveda_proto/grants.dart';
import 'package:boveda_proto/models.dart';
import 'package:boveda_proto/screens/advisor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _pending = 'Asesor pendiente de conexión';
const _formOnlyLabel = 'Asesor sin modelo de IA: solo formulario guiado';
const _notConnected = AdvisorStatus(
  status: 'not_connected',
  llm: false,
  label: _pending,
);
const _formOnly = AdvisorStatus(
  status: 'connected',
  llm: false,
  label: _formOnlyLabel,
);
const _full = AdvisorStatus(
  status: 'connected',
  llm: true,
  label: 'Asesor conectado',
);
const _unavailable503 = ApiException(
  statusCode: 503,
  code: 'advisor_not_connected',
  message: _pending,
);

class _Api extends Fake implements ApiClient {
  _Api(this.statuses);

  /// Cada consulta de estado consume la siguiente (la última se repite):
  /// AdvisorStatus o ApiException.
  final List<Object> statuses;
  int statusCalls = 0;
  final replies = <Object>[]; // AdvisorReply o ApiException
  final forms = <AdvisorForm?>[];

  @override
  Future<AdvisorStatus> advisorStatus() async {
    final i = statusCalls < statuses.length ? statusCalls : statuses.length - 1;
    statusCalls++;
    final next = statuses[i];
    if (next is ApiException) throw next;
    return next as AdvisorStatus;
  }

  @override
  Future<AdvisorReply> advise({
    List<String> messages = const [],
    AdvisorImage? image,
    AdvisorForm? form,
  }) async {
    forms.add(form);
    final next = replies.isEmpty
        ? const AdvisorReply(
            action: 'answer',
            text: 'Respuesta del asesor.',
            semaphore: 'green',
            kind: 'cobranza',
          )
        : replies.removeAt(0);
    if (next is ApiException) throw next;
    return next as AdvisorReply;
  }
}

final _session = Session(
  role: 'owner',
  permissions: const Permissions(
    createOrder: true,
    rejectOrder: true,
    requestReview: true,
  ),
  grants: Grants.all.toSet(),
);

Future<void> _show(WidgetTester tester, _Api api) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: AdvisorScreen(api: api, session: _session),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _input => find.byKey(const ValueKey('advisor-input'));
const _collection = 'Me presionan por un cobro';
const _noModelNote = 'Sin modelo de IA: usa los formularios guiados.';
const _notConnectedNote = 'El asesor todavía no está conectado';

bool _chipEnabled(WidgetTester tester, String label) =>
    tester
        .widget<ActionChip>(find.widgetWithText(ActionChip, label))
        .onPressed !=
    null;

bool _photoEnabled(WidgetTester tester) =>
    tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byTooltip('Adjuntar foto'),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed !=
    null;

void main() {
  group('estado 1: sin conexión', () {
    testWidgets(
      'not_connected: título del servidor, nada habilitado, reintento',
      (tester) async {
        final api = _Api([_notConnected]);
        await _show(tester, api);
        expect(find.text(_pending), findsOneWidget);
        expect(find.textContaining(_notConnectedNote), findsOneWidget);
        // No se confunde con «conectado sin modelo».
        expect(find.text(_noModelNote), findsNothing);
        expect(_chipEnabled(tester, _collection), isFalse);
        expect(_chipEnabled(tester, 'Revisar compra en abonos'), isFalse);
        expect(tester.widget<TextField>(_input).enabled, isFalse);
        expect(_photoEnabled(tester), isFalse);
        expect(find.text('Reintentar conexión'), findsOneWidget);
      },
    );

    testWidgets(
      'el estado responde 503: es «sin conexión», no un error de red',
      (tester) async {
        await _show(tester, _Api([_unavailable503]));
        expect(find.text(_pending), findsOneWidget);
        expect(find.textContaining('Asesor no disponible'), findsNothing);
        expect(find.textContaining(_notConnectedNote), findsOneWidget);
      },
    );

    testWidgets('Reintentar conexión vuelve a consultar y habilita el asesor', (
      tester,
    ) async {
      final api = _Api([_notConnected, _full]);
      await _show(tester, api);
      await tester.tap(find.text('Reintentar conexión'));
      await tester.pumpAndSettle();
      expect(api.statusCalls, 2);
      expect(find.text('Asesor conectado'), findsOneWidget);
      expect(find.textContaining(_notConnectedNote), findsNothing);
      expect(_chipEnabled(tester, _collection), isTrue);
      expect(tester.widget<TextField>(_input).enabled, isTrue);
    });

    testWidgets('un fallo de red al leer el estado sigue siendo distinto', (
      tester,
    ) async {
      await _show(
        tester,
        _Api([
          const ApiException(
            statusCode: 0,
            code: 'network_error',
            message: 'No se pudo conectar',
          ),
        ]),
      );
      expect(
        find.text('Asesor no disponible: No se pudo conectar'),
        findsOneWidget,
      );
      expect(find.textContaining(_notConnectedNote), findsNothing);
      expect(find.byTooltip('Reintentar'), findsOneWidget);
    });
  });

  group('estado 2: conectado sin modelo', () {
    testWidgets(
      'solo formulario guiado: texto y foto apagados, formularios no',
      (tester) async {
        await _show(tester, _Api([_formOnly]));
        expect(find.text(_formOnlyLabel), findsOneWidget);
        expect(find.text(_noModelNote), findsOneWidget);
        expect(find.textContaining(_notConnectedNote), findsNothing);
        expect(tester.widget<TextField>(_input).enabled, isFalse);
        expect(_photoEnabled(tester), isFalse);
        expect(_chipEnabled(tester, _collection), isTrue);
        expect(_chipEnabled(tester, 'Revisar oferta de préstamo'), isTrue);
      },
    );

    testWidgets('el formulario guiado se envía y responde sin modelo', (
      tester,
    ) async {
      final api = _Api([_formOnly]);
      await _show(tester, api);
      await tester.tap(find.text(_collection));
      await tester.pumpAndSettle();
      expect(api.forms, hasLength(1));
      expect(api.forms.single, isNotNull);
      expect(find.text('Respuesta del asesor.'), findsOneWidget);
    });
  });

  group('estado 3: conectado con modelo', () {
    testWidgets('texto, foto y formularios habilitados, sin avisos', (
      tester,
    ) async {
      await _show(tester, _Api([_full]));
      expect(find.text('Asesor conectado'), findsOneWidget);
      expect(find.text(_noModelNote), findsNothing);
      expect(find.textContaining(_notConnectedNote), findsNothing);
      expect(tester.widget<TextField>(_input).enabled, isTrue);
      expect(_photoEnabled(tester), isTrue);
      expect(_chipEnabled(tester, _collection), isTrue);
    });
  });

  group('503 al enviar: mensaje claro y reintento', () {
    testWidgets('Reintentar repite la consulta sin duplicar la burbuja', (
      tester,
    ) async {
      final api = _Api([_full])..replies.add(_unavailable503);
      await _show(tester, api);
      await tester.tap(find.text(_collection));
      await tester.pumpAndSettle();
      expect(find.text(_pending), findsWidgets);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Me presionan por un cobro.'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(api.forms, hasLength(2));
      expect(find.text('Respuesta del asesor.'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
      // La consulta de la persona sigue una sola vez.
      expect(find.text('Me presionan por un cobro.'), findsOneWidget);
    });

    testWidgets('si vuelve a fallar, el aviso y el reintento siguen ahí', (
      tester,
    ) async {
      final api = _Api([_full])
        ..replies.addAll([_unavailable503, _unavailable503]);
      await _show(tester, api);
      await tester.tap(find.text(_collection));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(api.forms, hasLength(2));
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('un error de validación (400/422) no ofrece reintentar', (
      tester,
    ) async {
      final api = _Api([_full])
        ..replies.add(
          const ApiException(
            statusCode: 422,
            code: 'validation_failed',
            message: 'Revisa los datos.',
          ),
        );
      await _show(tester, api);
      await tester.tap(find.text(_collection));
      await tester.pumpAndSettle();
      expect(find.text('Revisa los datos.'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
    });
  });
}
