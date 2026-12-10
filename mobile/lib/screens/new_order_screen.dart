import 'package:flutter/material.dart';

import '../api_client.dart';
import '../models.dart';
import 'new_supplier_screen.dart';

class NewOrderScreen extends StatefulWidget {
  const NewOrderScreen({
    super.key,
    required this.api,
    this.isOwner = false,
    this.canCreateSupplier = false,
  });

  final ApiClient api;

  /// El dueño verifica a sus proveedores: sin ninguno verificado se le dice
  /// dónde hacerlo en vez de pedirle que se lo pida a otra persona.
  final bool isOwner;

  /// Si puede dar de alta proveedores, con la lista vacía se le ofrece
  /// hacerlo desde aquí.
  final bool canCreateSupplier;

  @override
  State<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends State<NewOrderScreen> {
  final _amount = TextEditingController();
  final _destination = TextEditingController();
  List<Supplier>? _suppliers;
  Supplier? _supplier;
  String? _loadError;
  String? _error; // mensaje general del envío
  Map<String, String> _fields = {};
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  @override
  void dispose() {
    _amount.dispose();
    _destination.dispose();
    super.dispose();
  }

  Future<void> _loadSuppliers() async {
    setState(() => _loadError = null);
    try {
      final list = await widget.api.suppliers();
      if (!mounted) return;
      setState(() => _suppliers = list);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loadError = e.message);
    }
  }

  Future<void> _createSupplier() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            NewSupplierScreen(api: widget.api, isOwner: widget.isOwner),
      ),
    );
    if (mounted) _loadSuppliers();
  }

  void _useRegistered() {
    final s = _supplier;
    if (s != null) setState(() => _destination.text = s.registeredDestination);
  }

  /// El destino registrado con el último carácter cambiado a otro hex distinto.
  void _useAltered() {
    final s = _supplier;
    if (s == null) return;
    final d = s.registeredDestination;
    if (d.isEmpty) return;
    final last = d[d.length - 1].toLowerCase();
    final replacement = last == '0' ? '1' : '0';
    setState(
      () => _destination.text = d.substring(0, d.length - 1) + replacement,
    );
  }

  Future<void> _submit() async {
    final s = _supplier;
    if (_sending) return;
    if (s == null) {
      setState(() {
        _error = null;
        _fields = {'supplierId': 'Elige un proveedor.'};
      });
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _fields = {};
    });
    try {
      final order = await widget.api.createOrder(
        supplierId: s.id,
        amount: _amount.text,
        requestedDestination: _destination.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(order);
    } on ApiException catch (e) {
      if (!mounted) return;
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
    return Scaffold(
      appBar: AppBar(title: const Text('Nueva orden')),
      body: _body(),
    );
  }

  Widget _body() {
    final suppliers = _suppliers;
    if (suppliers == null) {
      if (_loadError == null) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _loadSuppliers,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final verified = suppliers.where((s) => s.isVerified).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<Supplier>(
          initialValue: _supplier,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Proveedor',
            border: const OutlineInputBorder(),
            errorText: _fields['supplierId'],
            errorMaxLines: 3,
          ),
          items: [
            for (final s in verified)
              DropdownMenuItem(
                value: s,
                child: Text(
                  '${s.name} · ${s.asset}/${s.network}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: _sending ? null : (s) => setState(() => _supplier = s),
        ),
        if (verified.isEmpty) ...[
          const SizedBox(height: 8),
          if (suppliers.isEmpty && widget.canCreateSupplier) ...[
            const Text(
              'Todavía no tienes proveedores. Da de alta el primero; '
              'cuando esté verificado podrás crearle órdenes.',
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _createSupplier,
                icon: const Icon(Icons.add),
                label: const Text('Da de alta tu primer proveedor'),
              ),
            ),
          ] else
            Text(
              widget.isOwner
                  ? 'No hay proveedores verificados. Verifica uno desde '
                        'Proveedores.'
                  : 'No hay proveedores verificados. Pide al dueño que '
                        'verifique uno.',
              style: TextStyle(color: scheme.error),
            ),
        ],
        const SizedBox(height: 16),
        TextField(
          controller: _amount,
          enabled: !_sending,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Importe',
            border: const OutlineInputBorder(),
            errorText: _fields['amount'],
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _destination,
          enabled: !_sending,
          minLines: 1,
          maxLines: 3,
          autocorrect: false,
          enableSuggestions: false,
          style: const TextStyle(fontFamily: 'monospace'),
          decoration: InputDecoration(
            labelText: 'Destino solicitado',
            border: const OutlineInputBorder(),
            errorText: _fields['requestedDestination'],
            errorMaxLines: 3,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(
              label: const Text('Usar destino registrado'),
              onPressed: _sending || _supplier == null ? null : _useRegistered,
            ),
            ActionChip(
              label: const Text('Usar destino alterado'),
              onPressed: _sending || _supplier == null ? null : _useAltered,
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: TextStyle(color: scheme.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _sending || verified.isEmpty ? null : _submit,
          child: _sending
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Crear orden'),
        ),
      ],
    );
  }
}
