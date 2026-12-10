import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../api_client.dart';
import '../models.dart';
import '../widgets/advisor_forms.dart';

/// Abre el selector de fotos. Se puede sustituir en pruebas.
typedef PhotoPicker = Future<XFile?> Function(ImageSource source);

Future<XFile?> _defaultPicker(ImageSource source) =>
    ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);

const _maxPhotoBytes = 4 * 1024 * 1024;
const _maxContext = 10;
const _maxTextLength = 2000;

/// Texto del servidor cuando el asesor no está conectado.
const _pendingLabel = 'Asesor pendiente de conexión';

/// Los tres estados que la persona distingue (más los transitorios).
enum _Mode {
  /// Aún se consulta `GET /api/advisor/status`.
  checking,

  /// No se pudo leer el estado (red, sesión...): se puede reintentar.
  unknown,

  /// Sin conexión con el asesor (`not_connected` o 503).
  notConnected,

  /// Conectado sin modelo: solo formularios guiados.
  formOnly,

  /// Conectado con modelo: formularios, texto libre y foto.
  full,
}

/// Mensaje de la conversación (solo en memoria; nada se persiste).
class _Msg {
  _Msg.user(this.text, {this.image})
    : fromUser = true,
      reply = null,
      retry = null,
      isError = false;
  _Msg.advisor(AdvisorReply r)
    : fromUser = false,
      text = r.text,
      reply = r,
      image = null,
      retry = null,
      isError = false;
  _Msg.error(this.text, {this.retry})
    : fromUser = false,
      reply = null,
      image = null,
      isError = true;

  final bool fromUser;

  /// Solo en errores que pueden pasar solos (sin conexión, 5xx): repite la
  /// misma consulta sin volver a mostrar la burbuja de la persona.
  final Future<void> Function()? retry;
  final String text;
  final Uint8List? image;
  final AdvisorReply? reply;
  final bool isError;
}

class AdvisorScreen extends StatefulWidget {
  const AdvisorScreen({
    super.key,
    required this.api,
    required this.session,
    this.photoPicker,
  });

  final ApiClient api;
  final Session session;

  /// Solo para pruebas; por defecto usa `image_picker`.
  final PhotoPicker? photoPicker;

  @override
  State<AdvisorScreen> createState() => _AdvisorScreenState();
}

class _AdvisorScreenState extends State<AdvisorScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Msg>[];
  List<String> _context = []; // textos de la persona desde la última respuesta
  AdvisorStatus? _status;
  String? _statusError;
  bool _statusNotConnected = false; // el propio estado respondió 503
  bool _sending = false;

  _Mode get _mode {
    final s = _status;
    if (s != null) {
      if (!s.connected) return _Mode.notConnected;
      return s.llm ? _Mode.full : _Mode.formOnly;
    }
    if (_statusNotConnected) return _Mode.notConnected;
    return _statusError != null ? _Mode.unknown : _Mode.checking;
  }

  bool get _llm => _mode == _Mode.full;
  bool get _hasText => _input.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    _loadStatus();
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _statusError = null;
      _statusNotConnected = false;
    });
    try {
      final s = await widget.api.advisorStatus();
      if (!mounted) return;
      setState(() => _status = s);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        // 503: el servidor no alcanza al asesor; no es un fallo de la red.
        _statusNotConnected = e.statusCode == 503;
        _status = null;
        _statusError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _statusError = 'No se pudo consultar el estado.');
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  /// Un único punto de envío: guardián de doble toque, burbuja de la persona,
  /// respuesta o error. [addToContext] es el texto que se acumula en el caso.
  Future<void> _ask({
    _Msg? bubble,
    String? addToContext,
    required Future<AdvisorReply> Function(List<String> context) call,
  }) async {
    if (_sending) return;
    var context = [..._context, ?addToContext];
    if (context.length > _maxContext) {
      context = context.sublist(context.length - _maxContext);
    }
    // Al reintentar no hay burbuja nueva: la de la persona ya está en pantalla.
    Future<void> again() => _ask(addToContext: addToContext, call: call);
    setState(() {
      _sending = true;
      if (bubble != null) _messages.add(bubble);
    });
    _scrollToEnd();
    try {
      final reply = await call(context);
      if (!mounted) return;
      setState(() {
        _messages.add(_Msg.advisor(reply));
        // clarify: el caso sigue abierto; answer: se cierra y se reinicia.
        _context = reply.needsClarification ? context : [];
      });
      // Si el estado era «sin conexión» y la consulta ya funciona, se pone al día.
      if (_mode == _Mode.notConnected || _mode == _Mode.unknown) {
        _loadStatus();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      final transient = e.statusCode == 0 || e.statusCode >= 500;
      setState(
        () => _messages.add(
          _Msg.error(
            e.statusCode == 503 ? _pendingLabel : e.message,
            retry: transient ? again : null,
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _messages.add(
          _Msg.error('No se pudo completar la consulta.', retry: again),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToEnd();
    }
  }

  Future<void> _sendText() async {
    if (_sending || !_llm) return;
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _input.clear();
    await _ask(
      bubble: _Msg.user(text),
      addToContext: text,
      call: (ctx) => widget.api.advise(messages: ctx),
    );
  }

  Future<void> _sendForm(AdvisorForm form) => _ask(
    bubble: _Msg.user(_summary(form)),
    call: (_) => widget.api.advise(form: form),
  );

  Future<void> _openStore() async {
    final form = await showModalBottomSheet<AdvisorForm>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AdvisorStoreFormSheet(),
    );
    if (form != null && mounted) await _sendForm(form);
  }

  Future<void> _openLoan() async {
    final form = await showModalBottomSheet<AdvisorForm>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AdvisorLoanFormSheet(),
    );
    if (form != null && mounted) await _sendForm(form);
  }

  Future<void> _pickPhoto() async {
    if (_sending || !_llm) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    final XFile? file;
    try {
      file = await (widget.photoPicker ?? _defaultPicker)(source);
    } on PlatformException {
      if (!mounted) return;
      setState(
        () => _messages.add(
          _Msg.error('No se pudo abrir la cámara o la galería.'),
        ),
      );
      return;
    }
    if (file == null || !mounted) return;

    final Uint8List bytes;
    try {
      bytes = await file.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      setState(() => _messages.add(_Msg.error('No se pudo leer la foto.')));
      return;
    } finally {
      _deleteTemp(file);
    }
    if (!mounted) return;
    if (bytes.length > _maxPhotoBytes) {
      setState(
        () => _messages.add(
          _Msg.error('La foto es demasiado grande (máximo 4 MiB).'),
        ),
      );
      _scrollToEnd();
      return;
    }
    final mediaType = _mediaType(
      file.name.isNotEmpty ? file.name : file.path,
      bytes,
    );
    if (mediaType == null) {
      setState(
        () => _messages.add(
          _Msg.error('Formato de imagen no admitido. Usa JPG, PNG o WebP.'),
        ),
      );
      return;
    }
    final image = AdvisorImage(
      mediaType: mediaType,
      dataBase64: base64Encode(bytes),
    );
    await _ask(
      bubble: _Msg.user('Foto enviada', image: bytes),
      call: (ctx) => widget.api.advise(messages: ctx, image: image),
    );
  }

  /// Borra el archivo temporal del selector; si no se puede, no pasa nada.
  void _deleteTemp(XFile file) {
    if (file.path.isEmpty) return;
    try {
      final f = File(file.path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  /// Repite la consulta que falló, quitando antes el aviso de error.
  Future<void> _retry(_Msg m) async {
    final retry = m.retry;
    if (retry == null || _sending) return;
    setState(() => _messages.remove(m));
    await retry();
  }

  void _reset() {
    setState(() {
      _messages.clear();
      _context = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asesor de créditos'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_comment_outlined),
            tooltip: 'Nueva consulta',
            onPressed: _sending ? null : _reset,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _StatusBand(
              mode: _mode,
              status: _status,
              error: _statusError,
              onRetry: _loadStatus,
            ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(12),
                children: [
                  _Shortcuts(
                    onStore: _openStore,
                    onLoan: _openLoan,
                    onCollection: () => _sendForm(AdvisorForm.collection()),
                    enabled: !_sending && _mode != _Mode.notConnected,
                  ),
                  if (_mode == _Mode.formOnly)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Sin modelo de IA: usa los formularios guiados.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  if (_mode == _Mode.notConnected)
                    _NotConnectedNote(onRetry: _loadStatus),
                  const SizedBox(height: 8),
                  for (final m in _messages)
                    _Bubble(
                      msg: m,
                      onRetry:
                          m.retry != null &&
                              !_sending &&
                              identical(m, _messages.last)
                          ? () => _retry(m)
                          : null,
                    ),
                  if (_sending) const _Bubble(thinking: true),
                ],
              ),
            ),
            _Composer(
              controller: _input,
              llm: _llm,
              sending: _sending,
              hasText: _hasText,
              clarifying: _context.isNotEmpty,
              onSend: _sendText,
              onPhoto: _pickPhoto,
            ),
          ],
        ),
      ),
    );
  }
}

String? _mediaType(String name, Uint8List bytes) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  // Sin extensión reconocible: se mira la firma del archivo.
  if (bytes.length > 12) {
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E) {
      return 'image/png';
    }
    if (String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return 'image/webp';
    }
  }
  return null;
}

/// Resumen legible de lo que la persona capturó en un formulario.
String _summary(AdvisorForm form) {
  final j = form.json;
  switch (j['kind']) {
    case 'tienda':
      final product = j['product'];
      return 'Compra en abonos${product != null ? ' ($product)' : ''}: '
          'contado \$${j['cashPrice']}, ${j['numberOfPayments']} pagos de '
          '\$${j['payment']} (${j['periodicity']}).';
    case 'prestamo':
      return 'Oferta de préstamo de ${j['lenderName']}: ofrecen '
          '\$${j['offeredAmount']}, depositan \$${j['depositedAmount']}, '
          'pagas \$${j['totalToPay']} en ${j['termDays']} días.';
    default:
      return 'Me presionan por un cobro.';
  }
}

class _StatusBand extends StatelessWidget {
  const _StatusBand({
    required this.mode,
    required this.status,
    required this.error,
    required this.onRetry,
  });

  final _Mode mode;
  final AdvisorStatus? status;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final String title = switch (mode) {
      // El texto lo decide el servidor; sin él, el fijo del contrato.
      _Mode.notConnected => status?.label ?? _pendingLabel,
      _Mode.formOnly || _Mode.full => status!.label,
      _Mode.unknown => 'Asesor no disponible: $error',
      _Mode.checking => 'Consultando asesor…',
    };
    final style = TextStyle(color: scheme.onSecondaryContainer);
    return Container(
      width: double.infinity,
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: style.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (mode == _Mode.unknown)
                IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Reintentar',
                  onPressed: onRetry,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              'No guardamos fotos ni conversaciones. '
              'Esto es información, no una recomendación de contratar.',
              style: style.copyWith(fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}

/// El asesor no responde: se dice claro y se ofrece volver a comprobarlo.
class _NotConnectedNote extends StatelessWidget {
  const _NotConnectedNote({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'El asesor todavía no está conectado, así que por ahora no se '
            'pueden enviar consultas. Inténtalo de nuevo en unos minutos.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar conexión'),
          ),
        ],
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({
    required this.onStore,
    required this.onLoan,
    required this.onCollection,
    required this.enabled,
  });

  final VoidCallback onStore, onLoan, onCollection;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, IconData icon, VoidCallback onTap) => Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: ActionChip(
        avatar: Icon(icon, size: 18),
        label: Text(label),
        onPressed: enabled ? onTap : null,
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        chip('Revisar compra en abonos', Icons.shopping_cart_outlined, onStore),
        chip(
          'Revisar oferta de préstamo',
          Icons.request_quote_outlined,
          onLoan,
        ),
        chip(
          'Me presionan por un cobro',
          Icons.warning_amber_outlined,
          onCollection,
        ),
      ],
    );
  }
}

Color _stripe(String? semaphore) => switch (semaphore) {
  'red' => Colors.red.shade400,
  'yellow' => Colors.amber.shade600,
  'green' => Colors.green.shade500,
  'gray' => Colors.grey.shade500,
  _ => Colors.transparent,
};

class _Bubble extends StatelessWidget {
  const _Bubble({this.msg, this.thinking = false, this.onRetry});

  final _Msg? msg;
  final bool thinking;

  /// Solo en el último aviso de error que se puede repetir.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final m = msg;
    final maxWidth = MediaQuery.sizeOf(context).width * 0.85;

    if (thinking || m == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text('Pensando…', style: theme.textTheme.bodyMedium),
        ),
      );
    }

    if (m.fromUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (m.image != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      m.image!,
                      key: const ValueKey('photo-thumbnail'),
                      width: 120,
                      height: 120,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const SizedBox(width: 120, height: 120),
                    ),
                  ),
                ),
              Text(m.text, style: TextStyle(color: scheme.onPrimaryContainer)),
            ],
          ),
        ),
      );
    }

    final reply = m.reply;
    final stripeColor = _stripe(reply?.semaphore);
    final warnings = reply?.warnings ?? const <String>[];
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            color: m.isError
                ? scheme.errorContainer
                : scheme.surfaceContainerHighest,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (reply?.semaphore != null)
                    Container(
                      key: ValueKey('semaphore-${reply!.semaphore}'),
                      width: 6,
                      color: stripeColor,
                    ),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            m.text,
                            style: m.isError
                                ? TextStyle(color: scheme.onErrorContainer)
                                : null,
                          ),
                          if (onRetry != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: TextButton.icon(
                                onPressed: onRetry,
                                icon: const Icon(Icons.refresh, size: 18),
                                label: const Text('Reintentar'),
                              ),
                            ),
                          if (warnings.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Avisos: ${warnings.join(', ')}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.outline,
                                ),
                              ),
                            ),
                        ],
                      ),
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

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.llm,
    required this.sending,
    required this.hasText,
    required this.clarifying,
    required this.onSend,
    required this.onPhoto,
  });

  final TextEditingController controller;
  final bool llm, sending, hasText, clarifying;
  final VoidCallback onSend, onPhoto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.photo_camera_outlined),
            tooltip: 'Adjuntar foto',
            onPressed: llm && !sending ? onPhoto : null,
          ),
          Expanded(
            child: TextField(
              key: const ValueKey('advisor-input'),
              controller: controller,
              enabled: llm,
              minLines: 1,
              maxLines: 4,
              maxLength: _maxTextLength,
              textInputAction: TextInputAction.send,
              buildCounter: (
                _, {
                required currentLength,
                required isFocused,
                maxLength,
              }) => null,
              decoration: InputDecoration(
                hintText: clarifying
                    ? 'Responde con más datos…'
                    : 'Cuéntame tu caso…',
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.send),
            tooltip: 'Enviar',
            onPressed: llm && hasText && !sending ? onSend : null,
          ),
        ],
      ),
    );
  }
}
