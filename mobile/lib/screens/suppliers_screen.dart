import 'package:flutter/material.dart';

import '../api_client.dart';
import '../grants.dart';
import '../models.dart';
import '../widgets/supplier_status_chip.dart';
import 'new_supplier_screen.dart';
import 'supplier_detail_screen.dart';

class SuppliersScreen extends StatefulWidget {
  const SuppliersScreen({super.key, required this.api, required this.session});

  final ApiClient api;
  final Session session;

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  List<Supplier>? _suppliers;
  String? _error;
  bool _loading = true;

  bool get _canRead => widget.session.can(Grants.suppliersRead);

  /// El alta se decide por permiso, no por rol: el dueño los tiene todos y el
  /// contador, solo los que el dueño le concedió.
  bool get _canCreate => _canRead && widget.session.can(Grants.suppliersCreate);

  @override
  void initState() {
    super.initState();
    _loading = _canRead;
    _load();
  }

  Future<void> _load() async {
    // Sin permiso para ver proveedores no se pregunta nada al servidor.
    if (!_canRead) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.api.suppliers();
      if (!mounted) return;
      setState(() => _suppliers = list);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Error inesperado: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Supplier supplier) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupplierDetailScreen(
          api: widget.api,
          session: widget.session,
          supplierId: supplier.id,
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _create() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            NewSupplierScreen(api: widget.api, isOwner: widget.session.isOwner),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Proveedores')),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: const Text('Alta de proveedor'),
            )
          : null,
      body: _body(),
    );
  }

  Widget _body() {
    if (!_canRead) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No tienes permiso para ver los proveedores.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final list = _suppliers;
    if (list == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'No se pudo cargar.', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'No se pudo actualizar: $_error',
                style: TextStyle(color: scheme.error),
              ),
            ),
          if (list.isEmpty)
            _EmptySuppliers(
              canCreate: _canCreate,
              isOwner: widget.session.isOwner,
              onCreate: _create,
            ),
          for (final s in list)
            _SupplierCard(supplier: s, onTap: () => _open(s)),
        ],
      ),
    );
  }
}

/// Estado vacío con salida: quien puede dar de alta ve el primer paso; quien
/// no, sabe a quién pedirlo.
class _EmptySuppliers extends StatelessWidget {
  const _EmptySuppliers({
    required this.canCreate,
    required this.isOwner,
    required this.onCreate,
  });

  final bool canCreate, isOwner;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Icon(Icons.storefront_outlined, size: 48),
          const SizedBox(height: 12),
          Text(
            'Todavía no hay proveedores.',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (canCreate) ...[
            Text(
              isOwner
                  ? 'Primer paso: da de alta un proveedor y verifícalo. '
                        'Después podrás crear órdenes de pago.'
                  : 'Da de alta un proveedor; el dueño lo verificará antes '
                        'de que se puedan crear órdenes.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('Da de alta tu primer proveedor'),
            ),
          ] else
            const Text(
              'Pide al dueño de la empresa que dé de alta los proveedores.',
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({required this.supplier, required this.onTap});

  final Supplier supplier;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(supplier.name, style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  SupplierStatusChip(supplier.status),
                  if (supplier.pendingChange != null)
                    const PendingChangeBadge(),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Red: ${supplier.network}',
                style: theme.textTheme.bodySmall,
              ),
              Text(
                'Activo: ${supplier.asset}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
