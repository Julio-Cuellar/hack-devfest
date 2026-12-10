import 'package:flutter/material.dart';

import '../api_client.dart';
import '../grants.dart';
import '../models.dart';
import '../widgets/destination_diff.dart';
import '../widgets/labels.dart';
import '../widgets/supplier_labels.dart';
import '../widgets/supplier_status_chip.dart';

class SupplierDetailScreen extends StatefulWidget {
  const SupplierDetailScreen({
    super.key,
    required this.api,
    required this.session,
    required this.supplierId,
  });

  final ApiClient api;
  final Session session;
  final String supplierId;

  @override
  State<SupplierDetailScreen> createState() => _SupplierDetailScreenState();
}

class _SupplierDetailScreenState extends State<SupplierDetailScreen> {
  SupplierDetail? _detail;
  String? _loadError;
  bool _loading = true;
  bool _busy = false;

  bool get _isOwner => widget.session.role == 'owner';
  bool get _isAccountant => widget.session.role == 'accountant';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final d = await widget.api.supplier(widget.supplierId);
      if (!mounted) return;
      setState(() {
        _detail = d;
        _loadError = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = 'Error inesperado: $e');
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

  /// Ejecuta una acción con guarda anti doble toque. Si el servidor responde
  /// con error se muestra su mensaje tal cual y se refresca el detalle.
  /// Devuelve true si la acción terminó bien.
  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    var ok = false;
    try {
      await action();
      ok = true;
    } on ApiException catch (e) {
      _snack(e.message);
      if (mounted) await _load();
    } catch (e) {
      _snack('Error inesperado: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    return ok;
  }

  void _apply(SupplierDetail d) {
    if (mounted) setState(() => _detail = d);
  }

  Future<void> _verify() async {
    final id = widget.supplierId;
    final ok = await _run(
      () async => _apply(await widget.api.verifySupplier(id)),
    );
    if (ok) _snack('Proveedor verificado');
  }

  Future<void> _rejectSupplier() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReasonDialog(title: 'Rechazar proveedor'),
    );
    if (reason == null) return;
    final id = widget.supplierId;
    final ok = await _run(
      () async => _apply(await widget.api.rejectSupplier(id, reason)),
    );
    if (ok) _snack('Proveedor rechazado');
  }

  Future<void> _approveChange(DestinationChange change) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ApproveDialog(change: change),
    );
    if (confirmed != true) return;
    final id = widget.supplierId;
    ChangeDecision? decision;
    final ok = await _run(() async {
      decision = await widget.api.approveDestinationChange(id, change.id);
      _apply(decision!.supplier);
    });
    if (ok && decision != null && mounted) {
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Cambio aprobado'),
          content: Text('Órdenes bloqueadas: ${decision!.blockedOrders}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cerrar'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _rejectChange(DestinationChange change) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReasonDialog(title: 'Rechazar cambio de cuenta'),
    );
    if (reason == null) return;
    final id = widget.supplierId;
    final ok = await _run(() async {
      final d = await widget.api.rejectDestinationChange(id, change.id, reason);
      _apply(d.supplier);
    });
    if (ok) _snack('Cambio de cuenta rechazado');
  }

  Future<void> _requestChange() async {
    if (_busy) return;
    final id = widget.supplierId;
    final result = await showDialog<Object>(
      context: context,
      builder: (_) => _RequestChangeDialog(
        submit: (newDestination, reason) => widget.api.requestDestinationChange(
          id,
          newDestination: newDestination,
          reason: reason,
        ),
      ),
    );
    if (result is SupplierDetail) {
      _apply(result);
      _snack('Cambio de cuenta solicitado');
    } else if (result is ApiException) {
      _snack(result.message);
      if (mounted) await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del proveedor')),
      body: _body(),
    );
  }

  Widget _body() {
    final detail = _detail;
    if (detail == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _loadError ?? 'No se pudo cargar.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    final s = detail.supplier;
    final theme = Theme.of(context);
    final pending = s.pendingChange;
    final past = detail.destinationChanges
        .where((c) => c.id != pending?.id)
        .toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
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
          Text(s.name, style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: SupplierStatusChip(s.status),
          ),
          const SizedBox(height: 8),
          Text('Red: ${s.network}'),
          Text('Activo: ${s.asset}'),
          if (s.createdAt != null) Text('Alta: ${formatDate(s.createdAt!)}'),
          const SizedBox(height: 12),
          _AddressBox(
            title: 'Destino registrado',
            value: s.registeredDestination,
          ),
          if (pending != null) ...[
            const SizedBox(height: 12),
            _PendingChangeCard(
              change: pending,
              current: s.registeredDestination,
            ),
          ],
          ..._actions(s, pending),
          if (past.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Solicitudes anteriores', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final c in past) _ChangeTile(c),
          ],
          const SizedBox(height: 24),
          Text('Historial', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (detail.events.isEmpty) const Text('Sin eventos.'),
          for (final e in detail.events) _EventTile(e),
        ],
      ),
    );
  }

  List<Widget> _actions(Supplier s, DestinationChange? pending) {
    final buttons = <Widget>[];
    if (_isOwner && s.status == 'pending_verification') {
      buttons
        ..add(
          FilledButton.icon(
            onPressed: _busy ? null : _verify,
            icon: const Icon(Icons.verified_outlined),
            label: const Text('Verificar'),
          ),
        )
        ..add(
          OutlinedButton.icon(
            onPressed: _busy ? null : _rejectSupplier,
            icon: const Icon(Icons.block),
            label: const Text('Rechazar'),
          ),
        );
    }
    if (_isOwner && pending != null) {
      buttons
        ..add(
          FilledButton.icon(
            onPressed: _busy ? null : () => _approveChange(pending),
            icon: const Icon(Icons.check),
            label: const Text('Aprobar cambio'),
          ),
        )
        ..add(
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _rejectChange(pending),
            icon: const Icon(Icons.close),
            label: const Text('Rechazar cambio'),
          ),
        );
    }
    if (_isAccountant &&
        widget.session.can(Grants.changesRequest) &&
        s.isVerified &&
        pending == null) {
      buttons.add(
        FilledButton.icon(
          onPressed: _busy ? null : _requestChange,
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Solicitar cambio de cuenta'),
        ),
      );
    }
    if (buttons.isEmpty) return const [];
    return [
      const SizedBox(height: 16),
      for (final b in buttons) ...[b, const SizedBox(height: 8)],
      if (_busy) const LinearProgressIndicator(),
    ];
  }
}

class _AddressBox extends StatelessWidget {
  const _AddressBox({required this.title, required this.value});

  final String title, value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          SelectableText(
            value,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _PendingChangeCard extends StatelessWidget {
  const _PendingChangeCard({required this.change, required this.current});

  final DestinationChange change;
  final String current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.tertiary, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.swap_horiz, color: scheme.tertiary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cambio de cuenta pendiente',
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DestinationDiff(
            expected: current,
            actual: change.newDestination,
            expectedLabel: 'Cuenta registrada',
            actualLabel: 'Cuenta propuesta',
          ),
          const SizedBox(height: 8),
          Text('Motivo: ${change.reason}'),
          Text(
            'Solicitado: ${formatDate(change.createdAt)}',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _ChangeTile extends StatelessWidget {
  const _ChangeTile(this.change);

  final DestinationChange change;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Solicitud ${changeStatusLabel(change.status).toLowerCase()}',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            SelectableText(
              change.newDestination,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
            Text('Motivo: ${change.reason}', style: theme.textTheme.bodySmall),
            if (change.decisionReason != null)
              Text(
                'Decisión: ${change.decisionReason}',
                style: theme.textTheme.bodySmall,
              ),
            Text(
              'Solicitada: ${formatDate(change.createdAt)}',
              style: theme.textTheme.bodySmall,
            ),
            if (change.decidedAt != null)
              Text(
                'Resuelta: ${formatDate(change.decidedAt!)}',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile(this.event);

  final SupplierEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              supplierEventLabel(event.type),
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(formatDate(event.createdAt), style: theme.textTheme.bodySmall),
            if (event.reason != null)
              Text('Motivo: ${event.reason}', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title});

  final String title;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_done) return;
    if (_formKey.currentState!.validate()) {
      _done = true;
      Navigator.of(context).pop(_controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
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

class _ApproveDialog extends StatefulWidget {
  const _ApproveDialog({required this.change});

  final DestinationChange change;

  @override
  State<_ApproveDialog> createState() => _ApproveDialogState();
}

class _ApproveDialogState extends State<_ApproveDialog> {
  bool _done = false;

  void _close(bool value) {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Aprobar cambio de cuenta'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Las órdenes pendientes con la cuenta anterior quedarán bloqueadas.',
            ),
            const SizedBox(height: 12),
            Text(
              'Cuenta propuesta',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            SelectableText(
              widget.change.newDestination,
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
          child: const Text('Aprobar'),
        ),
      ],
    );
  }
}

/// Pide cuenta nueva y motivo. Los errores 422 se muestran bajo cada campo sin
/// cerrar el diálogo; cualquier otro error se devuelve a la pantalla.
class _RequestChangeDialog extends StatefulWidget {
  const _RequestChangeDialog({required this.submit});

  final Future<SupplierDetail> Function(String newDestination, String reason)
  submit;

  @override
  State<_RequestChangeDialog> createState() => _RequestChangeDialogState();
}

class _RequestChangeDialogState extends State<_RequestChangeDialog> {
  final _account = TextEditingController();
  final _reason = TextEditingController();
  Map<String, String> _fields = {};
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _account.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
      _fields = {};
    });
    try {
      final d = await widget.submit(_account.text.trim(), _reason.text.trim());
      if (mounted) Navigator.of(context).pop(d);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.fields.isEmpty) {
        Navigator.of(context).pop(e);
        return;
      }
      setState(() {
        _error = e.message;
        _fields = e.fields;
        _sending = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Error inesperado: $e';
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Solicitar cambio de cuenta'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _account,
              enabled: !_sending,
              minLines: 1,
              maxLines: 3,
              autocorrect: false,
              enableSuggestions: false,
              style: const TextStyle(fontFamily: 'monospace'),
              decoration: InputDecoration(
                labelText: 'Cuenta nueva',
                border: const OutlineInputBorder(),
                errorText: _fields['newDestination'],
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              enabled: !_sending,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Motivo',
                border: const OutlineInputBorder(),
                errorText: _fields['reason'],
                errorMaxLines: 3,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: const Text('Solicitar'),
        ),
      ],
    );
  }
}
