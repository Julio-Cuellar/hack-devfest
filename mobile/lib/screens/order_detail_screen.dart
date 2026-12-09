import 'package:flutter/material.dart';

import '../api_client.dart';
import '../models.dart';
import '../widgets/destination_diff.dart';
import '../widgets/labels.dart';
import '../widgets/status_chip.dart';

class OrderDetailScreen extends StatefulWidget {
  const OrderDetailScreen({
    super.key,
    required this.api,
    required this.permissions,
    required this.order,
  });

  final ApiClient api;
  final Permissions permissions;
  final Order order;

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Order _order = widget.order;
  bool _loading = true;
  bool _busy = false;
  bool _confirming = false; // diálogo de confirmación abierto
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final o = await widget.api.order(_order.id);
      if (!mounted) return;
      setState(() {
        _order = o;
        _loadError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Ejecuta una acción con guarda anti doble toque y manejo de errores.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted && e.order != null) setState(() => _order = e.order!);
      _snack(e.message);
    } catch (e) {
      _snack('Error inesperado: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Pide confirmación explícita antes de la revisión; un segundo toque con el
  /// diálogo abierto o la revisión en curso no hace nada.
  Future<void> _askReview() async {
    if (_busy || _confirming) return;
    _confirming = true;
    final bool? ok;
    try {
      ok = await showDialog<bool>(
        context: context,
        builder: (_) => _ConfirmReviewDialog(order: _order),
      );
    } finally {
      _confirming = false;
    }
    if (ok == true && mounted) await _review();
  }

  Future<void> _review() => _run(() async {
    final r = await widget.api.review(_order.id);
    if (!mounted) return;
    setState(() => _order = r.order);
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Resultado de la revisión'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Outcome: ${r.outcome}'),
              if (r.result != null) Text('Resultado: ${r.result}'),
              const SizedBox(height: 8),
              Text(r.integrationLabel),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    await _load();
  });

  Future<void> _reject() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReasonDialog(),
    );
    if (reason == null) return;
    await _run(() async {
      final o = await widget.api.reject(_order.id, reason);
      if (!mounted) return;
      setState(() => _order = o);
      _snack('Orden rechazada');
      await _load();
    });
  }

  Future<void> _doubleClick() => _run(() async {
    Future<String> attempt(int n) async {
      try {
        final r = await widget.api.review(_order.id);
        return 'Llamada $n: éxito, outcome ${r.outcome}';
      } on ApiException catch (e) {
        return 'Llamada $n: error ${e.statusCode} (${e.code})\n${e.message}';
      } catch (e) {
        return 'Llamada $n: error inesperado: $e';
      }
    }

    final results = await Future.wait([attempt(1), attempt(2)]);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Prueba de doble clic'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final r in results)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(r),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
    await _load();
  });

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final theme = Theme.of(context);
    final p = widget.permissions;
    final blocked = o.status == 'blocked';
    final events = [...o.events]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de la orden')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading) const LinearProgressIndicator(),
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'No se pudo actualizar: $_loadError',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: Text(o.supplierName, style: theme.textTheme.titleLarge),
              ),
              const SizedBox(width: 8),
              StatusChip(o.status),
            ],
          ),
          const SizedBox(height: 8),
          Text('${o.amount} ${o.asset}', style: theme.textTheme.headlineSmall),
          Text('Red: ${o.network}'),
          if (o.reason != null) ...[
            const SizedBox(height: 8),
            Text('Motivo: ${o.reason}'),
          ],
          const SizedBox(height: 16),
          if (o.destinationsDiffer) _DiffBanner(theme),
          DestinationDiff(
            expected: o.registeredDestinationSnapshot,
            actual: o.requestedDestination,
          ),
          const SizedBox(height: 16),
          if (p.requestReview || p.rejectOrder) ...[
            if (blocked)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Destino alterado: bloqueada',
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (p.requestReview)
              FilledButton.icon(
                onPressed: _busy || blocked ? null : _askReview,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Solicitar revisión'),
              ),
            if (p.rejectOrder) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy || blocked ? null : _reject,
                icon: const Icon(Icons.block),
                label: const Text('Rechazar'),
              ),
            ],
            if (p.requestReview) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _busy ? null : _doubleClick,
                icon: const Icon(Icons.science_outlined),
                label: const Text('Probar doble clic'),
              ),
            ],
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(),
              ),
          ],
          const SizedBox(height: 24),
          Text('Historial', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (events.isEmpty) const Text('Sin eventos.'),
          for (final e in events) _EventTile(e),
        ],
      ),
    );
  }
}

class _DiffBanner extends StatelessWidget {
  const _DiffBanner(this.theme);

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: scheme.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'El destino solicitado no coincide con el registrado.',
              style: TextStyle(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile(this.event);

  final OrderEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = <String>[
      formatDate(event.createdAt),
      if (event.reason != null) 'Motivo: ${event.reason}',
      if (event.integrationMode != null)
        'Integración: ${integrationModeLabel(event.integrationMode!)}',
      if (event.integrationReference != null)
        'Referencia: ${event.integrationReference}',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(eventLabel(event.type), style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final l in lines) Text(l, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog();

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rechazar orden'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Motivo (obligatorio)',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Escribe un motivo.' : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Rechazar')),
      ],
    );
  }
}

class _ConfirmReviewDialog extends StatefulWidget {
  const _ConfirmReviewDialog({required this.order});

  final Order order;

  @override
  State<_ConfirmReviewDialog> createState() => _ConfirmReviewDialogState();
}

class _ConfirmReviewDialogState extends State<_ConfirmReviewDialog> {
  bool _done = false; // evita cerrar dos veces con toques seguidos

  void _close(bool value) {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('¿Solicitar la revisión?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Revisa los datos antes de solicitar la revisión.'),
            const SizedBox(height: 12),
            Text('Proveedor: ${o.supplierName}'),
            Text('Importe: ${o.amount} ${o.asset}'),
            Text('Red: ${o.network}'),
            const SizedBox(height: 8),
            Text('Destino solicitado', style: theme.textTheme.labelMedium),
            SelectableText(
              o.requestedDestination,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _close(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => _close(true),
          child: const Text('Confirmar revisión'),
        ),
      ],
    );
  }
}
