import 'package:flutter/material.dart';

import '../api_client.dart';
import '../models.dart';

class NewSupplierScreen extends StatefulWidget {
  const NewSupplierScreen({super.key, required this.api, this.isOwner = false});

  final ApiClient api;

  /// El dueño verifica él mismo al proveedor; el aviso le dice cuál es el
  /// siguiente paso.
  final bool isOwner;

  @override
  State<NewSupplierScreen> createState() => _NewSupplierScreenState();
}

class _NewSupplierScreenState extends State<NewSupplierScreen> {
  final _name = TextEditingController();
  final _network = TextEditingController(
    text: 'EVM · red de prueba (por confirmar)',
  );
  final _asset = TextEditingController(text: 'USDC (prueba)');
  final _destination = TextEditingController();
  String? _error;
  Map<String, String> _fields = {};
  bool _sending = false;

  @override
  void dispose() {
    _name.dispose();
    _network.dispose();
    _asset.dispose();
    _destination.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
      _fields = {};
    });
    // Se captura antes del await: el SnackBar se muestra en la pantalla anterior.
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await widget.api.createSupplier(
        name: _name.text.trim(),
        network: _network.text.trim(),
        asset: _asset.text.trim(),
        registeredDestination: _destination.text.trim(),
      );
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              widget.isOwner
                  ? 'Proveedor creado: pendiente de verificación. Ábrelo y '
                        'verifícalo para poder crear órdenes.'
                  : 'Proveedor creado: pendiente de verificación',
            ),
          ),
        );
      if (mounted) navigator.pop();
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
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Alta de proveedor')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field(_name, 'Nombre', 'name'),
          const SizedBox(height: 16),
          _field(_network, 'Red', 'network'),
          const SizedBox(height: 16),
          _field(_asset, 'Activo', 'asset'),
          const SizedBox(height: 16),
          _field(
            _destination,
            'Destino registrado',
            'registeredDestination',
            mono: true,
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: scheme.error)),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _sending ? null : _submit,
            child: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Dar de alta'),
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String key, {
    bool mono = false,
  }) {
    return TextField(
      controller: controller,
      enabled: !_sending,
      minLines: 1,
      maxLines: mono ? 3 : 2,
      autocorrect: false,
      enableSuggestions: !mono,
      style: mono ? const TextStyle(fontFamily: 'monospace') : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        errorText: _fields[key],
        errorMaxLines: 3,
      ),
    );
  }
}
