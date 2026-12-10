import 'dart:async';

import 'package:flutter/material.dart';

import '../api_client.dart';
import '../grants.dart';
import '../models.dart';
import '../widgets/labels.dart';
import '../widgets/status_chip.dart';
import 'advisor_screen.dart';
import 'new_order_screen.dart';
import 'new_supplier_screen.dart';
import 'order_detail_screen.dart';
import 'suppliers_screen.dart';

/// Agrupaciones de estados que usan el resumen y el filtro.
enum OrderFilter {
  all('Todas'),
  pending('Pendientes'),
  blocked('Bloqueadas'),
  reviewRequested('Revisión solicitada'),
  rejected('Rechazadas'),
  other('Otras');

  const OrderFilter(this.label);

  final String label;

  static OrderFilter of(String status) => switch (status) {
    'pending' => pending,
    'blocked' => blocked,
    'review_requested' => reviewRequested,
    'rejected' => rejected,
    _ => other,
  };

  bool matches(Order o) => this == all || of(o.status) == this;
}

const _scale = 18;
final _unit = BigInt.from(10).pow(_scale);

/// Texto decimal -> entero escalado a 18 decimales (nada de double).
/// Devuelve null si no es un decimal sin signo.
BigInt? parseScaledDecimal(String text) {
  final m = RegExp(r'^(\d+)(?:\.(\d+))?$').firstMatch(text.trim());
  if (m == null) return null;
  final frac = (m.group(2) ?? '').padRight(_scale, '0').substring(0, _scale);
  return BigInt.parse(m.group(1)!) * _unit + BigInt.parse(frac);
}

/// Formatea con 2 decimales, redondeando a la mitad hacia arriba.
String formatScaledTwoDecimals(BigInt scaled) {
  final step = BigInt.from(10).pow(_scale - 2);
  final cents = (scaled + step ~/ BigInt.two) ~/ step;
  final hundred = BigInt.from(100);
  final whole = cents ~/ hundred;
  final rest = (cents % hundred).toInt().toString().padLeft(2, '0');
  return '$whole.$rest';
}

/// Importe pendiente (solo órdenes `pending`) por activo, ordenado por activo.
Map<String, String> pendingTotalsByAsset(Iterable<Order> orders) {
  final totals = <String, BigInt>{};
  for (final o in orders) {
    if (o.status != 'pending') continue;
    final v = parseScaledDecimal(o.amount);
    if (v == null) continue;
    totals.update(o.asset, (t) => t + v, ifAbsent: () => v);
  }
  final assets = totals.keys.toList()..sort();
  return {for (final a in assets) a: formatScaledTwoDecimals(totals[a]!)};
}

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({
    super.key,
    required this.api,
    required this.session,
    this.refreshInterval = const Duration(seconds: 5),
    this.extraActions = const [],
    this.showRoleSwitch = true,
  });

  final ApiClient api;
  final Session session;

  /// Acciones que se añaden al final de la barra (por ejemplo, el menú de la
  /// cuenta).
  final List<Widget> extraActions;

  /// El botón «Cambiar de rol» solo tiene sentido en el modo demostración.
  final bool showRoleSwitch;

  /// Cada cuánto se actualiza la lista en silencio.
  final Duration refreshInterval;

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen>
    with WidgetsBindingObserver {
  List<Order>? _orders;

  /// Solo se consulta con cero órdenes, para decidir el primer paso del
  /// estado vacío. Nulo = no se sabe (no se pudo consultar o no hace falta).
  List<Supplier>? _suppliers;
  IntegrationStatus? _integration;
  String? _integrationError;
  String? _error;
  bool _loading = true;
  bool _offline = false;
  bool _inFlight = false;
  bool _background = false;
  int _covered = 0; // pantallas apiladas encima de ésta
  OrderFilter _filter = OrderFilter.all;
  Timer? _refreshTimer;
  Timer? _ageTimer;
  final ValueNotifier<int> _age = ValueNotifier<int>(0);

  bool get _active => !_background && _covered == 0;

  bool get _canReadOrders => widget.session.can(Grants.ordersRead);
  bool get _canReadSuppliers => widget.session.can(Grants.suppliersRead);

  /// El servidor decide con `permissions.createOrder`; la app pide además el
  /// permiso de la función y poder ver la lista (el formulario elige de ella).
  bool get _canCreateOrder =>
      widget.session.permissions.createOrder &&
      widget.session.can(Grants.ordersCreate) &&
      _canReadSuppliers;

  bool get _canCreateSupplier =>
      _canReadSuppliers && widget.session.can(Grants.suppliersCreate);

  /// Con la lista de órdenes vacía, mira los proveedores para saber cuál es el
  /// primer paso. Un fallo aquí no molesta: el estado vacío usa el paso general.
  Future<void> _loadSuppliersIfEmpty(List<Order> orders) async {
    if (orders.isNotEmpty || !_canReadSuppliers) {
      _suppliers = null;
      return;
    }
    try {
      final list = await widget.api.suppliers();
      if (mounted) setState(() => _suppliers = list);
    } catch (_) {
      if (mounted) setState(() => _suppliers = null);
    }
  }

  @override
  void initState() {
    super.initState();
    _loading = _canReadOrders;
    WidgetsBinding.instance.addObserver(this);
    _ageTimer = Timer.periodic(const Duration(seconds: 1), (_) => _age.value++);
    _syncTimer();
    _load();
  }

  @override
  void didUpdateWidget(covariant OrdersScreen old) {
    super.didUpdateWidget(old);
    if (old.refreshInterval != widget.refreshInterval) _syncTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _ageTimer?.cancel();
    _age.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final background = state != AppLifecycleState.resumed;
    if (background == _background) return;
    _background = background;
    _syncTimer();
    if (!background && _active) _load();
  }

  void _syncTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = _active
        ? Timer.periodic(widget.refreshInterval, (_) => _silentRefresh())
        : null;
  }

  /// Actualización periódica: sin spinner; si falla conserva los datos.
  Future<void> _silentRefresh() async {
    if (!mounted || !_active || _inFlight || !_canReadOrders) return;
    _inFlight = true;
    try {
      try {
        final integration = await widget.api.integration();
        _integration = integration;
        _integrationError = null;
      } catch (_) {
        // Conserva la banda anterior.
      }
      final orders = await widget.api.orders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _offline = false;
        _error = null;
      });
      _age.value = 0;
      await _loadSuppliersIfEmpty(orders);
    } catch (_) {
      if (mounted) setState(() => _offline = true);
    } finally {
      _inFlight = false;
    }
  }

  Future<void> _load() async {
    // Sin permiso para ver órdenes no se pregunta nada al servidor.
    if (!_canReadOrders) return;
    _inFlight = true;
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
      setState(() {
        _orders = orders;
        _offline = false;
      });
      _age.value = 0;
      await _loadSuppliersIfEmpty(orders);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Error inesperado: $e');
    } finally {
      _inFlight = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Empuja una pantalla pausando la actualización automática mientras esté
  /// encima; al volver reanuda y refresca.
  Future<T?> _push<T>(Route<T> route) async {
    _covered++;
    _syncTimer();
    final result = await Navigator.of(context).push<T>(route);
    _covered--;
    if (!mounted) return result;
    _syncTimer();
    _load();
    return result;
  }

  Future<void> _open(Order order) => _push<void>(
    MaterialPageRoute<void>(
      builder: (_) => OrderDetailScreen(
        api: widget.api,
        permissions: widget.session.permissions,
        order: order,
      ),
    ),
  );

  Future<void> _create() async {
    final created = await _push<Order>(
      MaterialPageRoute<Order>(
        builder: (_) => NewOrderScreen(
          api: widget.api,
          isOwner: widget.session.isOwner,
          canCreateSupplier: _canCreateSupplier,
        ),
      ),
    );
    if (!mounted) return;
    if (created != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Orden creada: ${statusLabel(created.status)}')),
      );
    }
  }

  Future<void> _createSupplier() => _push<void>(
    MaterialPageRoute<void>(
      builder: (_) =>
          NewSupplierScreen(api: widget.api, isOwner: widget.session.isOwner),
    ),
  );

  Future<void> _openSuppliers() => _push<void>(
    MaterialPageRoute<void>(
      builder: (_) => SuppliersScreen(api: widget.api, session: widget.session),
    ),
  );

  Future<void> _openAdvisor() => _push<void>(
    MaterialPageRoute<void>(
      builder: (_) => AdvisorScreen(api: widget.api, session: widget.session),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Órdenes · ${roleLabel(widget.session.role)}'),
        actions: [
          if (_canReadSuppliers)
            IconButton(
              icon: const Icon(Icons.storefront_outlined),
              tooltip: 'Proveedores',
              onPressed: _openSuppliers,
            ),
          if (widget.session.can(Grants.advisorUse))
            IconButton(
              icon: const Icon(Icons.support_agent),
              tooltip: 'Asesor de créditos',
              onPressed: _openAdvisor,
            ),
          if (widget.showRoleSwitch)
            IconButton(
              icon: const Icon(Icons.swap_horiz),
              tooltip: 'Cambiar de rol',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ...widget.extraActions,
        ],
      ),
      // El formulario elige un proveedor de la lista: pide también poder verla.
      floatingActionButton: _canCreateOrder
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: const Text('Nueva orden'),
            )
          : null,
      body: Column(
        children: [
          if (_canReadOrders)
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
    if (!_canReadOrders) {
      final other = _canReadSuppliers || widget.session.can(Grants.advisorUse);
      return _NoAccess(
        text: other
            ? 'No tienes permiso para ver las órdenes.'
            : 'Tu cuenta todavía no tiene permisos. Pide al dueño de la '
                  'empresa que te dé acceso.',
      );
    }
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
                const SizedBox(height: 48),
                _EmptyOrders(
                  step: _emptyStep(),
                  onRetry: _load,
                  onCreateSupplier: _createSupplier,
                  onOpenSuppliers: _openSuppliers,
                  onCreateOrder: _create,
                ),
              ],
            )
          : _list(orders),
    );
  }

  /// Primer paso que se ofrece con cero órdenes.
  _EmptyStep _emptyStep() {
    final suppliers = _suppliers;
    if (suppliers != null && _canCreateSupplier && suppliers.isEmpty) {
      return _EmptyStep.createSupplier;
    }
    if (suppliers != null &&
        suppliers.isNotEmpty &&
        !suppliers.any((s) => s.isVerified)) {
      return widget.session.isOwner
          ? _EmptyStep.verifySupplier
          : _EmptyStep.waitForVerification;
    }
    if (_canCreateOrder) return _EmptyStep.createOrder;
    if (_canCreateSupplier) return _EmptyStep.createSupplier;
    return _EmptyStep.none;
  }

  Widget _list(List<Order> orders) {
    final visible = orders.where(_filter.matches).toList();
    final hasError = _error != null;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
      children: [
        if (hasError)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'No se pudo actualizar: $_error',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        _Summary(orders: orders),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final f in OrderFilter.values)
              FilterChip(
                label: Text(f.label),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f),
              ),
          ],
        ),
        _Freshness(age: _age, offline: _offline),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: Text('No hay órdenes con este filtro.')),
          )
        else
          for (final order in visible)
            _OrderCard(order: order, onTap: () => _open(order)),
      ],
    );
  }
}

enum _EmptyStep {
  createSupplier,
  verifySupplier,
  waitForVerification,
  createOrder,
  none,
}

/// Estado vacío de las órdenes: indica el siguiente paso en vez de dejar una
/// pantalla sin salida (proveedor, verificación, primera orden).
class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders({
    required this.step,
    required this.onRetry,
    required this.onCreateSupplier,
    required this.onOpenSuppliers,
    required this.onCreateOrder,
  });

  final _EmptyStep step;
  final VoidCallback onRetry, onCreateSupplier, onOpenSuppliers, onCreateOrder;

  @override
  Widget build(BuildContext context) {
    if (step == _EmptyStep.none) {
      return _Message(
        icon: Icons.inbox_outlined,
        text: 'No hay órdenes todavía.',
        onRetry: onRetry,
      );
    }
    final (String hint, String? label, VoidCallback? action) = switch (step) {
      _EmptyStep.createSupplier => (
        'Primer paso: da de alta un proveedor. Después de verificarlo '
            'podrás crear órdenes de pago.',
        'Da de alta tu primer proveedor',
        onCreateSupplier,
      ),
      _EmptyStep.verifySupplier => (
        'Tu proveedor está pendiente de verificación. Verifícalo para poder '
            'crear órdenes.',
        'Ver proveedores',
        onOpenSuppliers,
      ),
      _EmptyStep.waitForVerification => (
        'Hay proveedores pendientes de verificación. El dueño debe '
            'verificar uno antes de crear órdenes.',
        null,
        null,
      ),
      _ => (
        'Captura la primera orden de pago para un proveedor verificado.',
        'Crea tu primera orden',
        onCreateOrder,
      ),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined, size: 48),
            const SizedBox(height: 12),
            Text(
              'No hay órdenes todavía.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(hint, textAlign: TextAlign.center),
            if (label != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: action, child: Text(label)),
            ],
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.orders});

  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    int count(OrderFilter f) =>
        orders.where((o) => OrderFilter.of(o.status) == f).length;
    final totals = pendingTotalsByAsset(orders);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final f in OrderFilter.values.skip(1))
                  Text(
                    '${f.label}: ${count(f)}',
                    style: theme.textTheme.bodyMedium,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Importe pendiente', style: theme.textTheme.labelMedium),
            if (totals.isEmpty)
              Text('0.00', style: theme.textTheme.titleMedium)
            else
              for (final e in totals.entries)
                Text('${e.value} ${e.key}', style: theme.textTheme.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _Freshness extends StatelessWidget {
  const _Freshness({required this.age, required this.offline});

  final ValueNotifier<int> age;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        spacing: 12,
        children: [
          ValueListenableBuilder<int>(
            valueListenable: age,
            builder: (_, seconds, _) =>
                Text('Actualizado hace $seconds s', style: small),
          ),
          if (offline)
            Text(
              'Sin conexión, reintentando…',
              style: small?.copyWith(color: theme.colorScheme.error),
            ),
        ],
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

/// Estado vacío de una persona sin permiso: sin reintento, porque reintentar
/// no cambia nada hasta que el dueño le dé acceso.
class _NoAccess extends StatelessWidget {
  const _NoAccess({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Semantics(
          container: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline, size: 48),
              const SizedBox(height: 12),
              Text(text, textAlign: TextAlign.center),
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
