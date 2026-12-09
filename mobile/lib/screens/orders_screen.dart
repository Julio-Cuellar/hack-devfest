import 'package:flutter/material.dart';

import '../api_client.dart';
import '../models.dart';
import '../widgets/labels.dart';
import '../widgets/status_chip.dart';
import 'new_order_screen.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key, required this.api, required this.session});

  final ApiClient api;
  final Session session;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  List<Order>? _orders;
  IntegrationStatus? _integration;
  String? _integrationError;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // La banda de integración no debe impedir ver las órdenes.
      try {
        final integration = await widget.api.integration();
        _integration = integration;
        _integrationError = null;
      } on ApiException catch (e) {
        _integration = null;
        _integrationError = e.message;
      }
      final orders = await widget.api.orders();
      if (!mounted) return;
      setState(() => _orders = orders);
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

  Future<void> _open(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(
          api: widget.api,
          permissions: widget.session.permissions,
          order: order,
        ),
      ),
    );
    if (mounted) _load();
  }

  Future<void> _create() async {
    final created = await Navigator.of(context).push<Order>(
      MaterialPageRoute<Order>(builder: (_) => NewOrderScreen(api: widget.api)),
    );
    if (!mounted) return;
    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Orden creada: ${statusLabel(created.status)}')),
      );
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Órdenes · ${roleLabel(widget.session.role)}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Cambiar de rol',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      floatingActionButton: widget.session.permissions.createOrder
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: const Text('Nueva orden'),
            )
          : null,
      body: Column(
        children: [
          _IntegrationBand(
            status: _integration,
            error: _integrationError,
            loading: _loading && _integration == null,
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    final orders = _orders;
    if (orders == null && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (orders == null) {
      return _Message(
        icon: Icons.error_outline,
        text: _error ?? 'No se pudieron cargar las órdenes.',
        onRetry: _load,
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: orders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                _Message(
                  icon: Icons.inbox_outlined,
                  text: 'No hay órdenes todavía.',
                  onRetry: _load,
                ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
              itemCount: orders.length + (_error != null ? 1 : 0),
              itemBuilder: (context, i) {
                if (i == 0 && _error != null) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'No se pudo actualizar: $_error',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  );
                }
                final order = orders[i - (_error != null ? 1 : 0)];
                return _OrderCard(order: order, onTap: () => _open(order));
              },
            ),
    );
  }
}

class _IntegrationBand extends StatelessWidget {
  const _IntegrationBand({this.status, this.error, required this.loading});

  final IntegrationStatus? status;
  final String? error;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = status;
    final String title;
    String? detail;
    if (s != null) {
      title = s.label; // tal cual lo devuelve el servidor
      detail = '${s.operation} · ${s.network}';
    } else if (error != null) {
      title = 'Integración no disponible: $error';
    } else {
      title = loading ? 'Consultando integración…' : '';
    }
    return Container(
      width: double.infinity,
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: scheme.onSecondaryContainer,
            ),
          ),
          if (detail != null)
            Text(detail, style: TextStyle(color: scheme.onSecondaryContainer)),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final Order order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.supplierName,
                      style: theme.textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusChip(order.status),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${order.amount} ${order.asset}',
                style: theme.textTheme.titleLarge,
              ),
              Text(order.network, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    required this.onRetry,
  });

  final IconData icon;
  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
