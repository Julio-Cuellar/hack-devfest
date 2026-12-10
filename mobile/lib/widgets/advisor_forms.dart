import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models.dart';

/// Normaliza un importe escrito por la persona («$1,299.50» -> «1299.50»).
/// Devuelve null si no es un decimal sin signo de hasta 2 decimales.
String? normalizeAmount(String raw) {
  final cleaned = raw.replaceAll(RegExp(r'[\s$,]'), '');
  return RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(cleaned) ? cleaned : null;
}

bool _isZero(String normalized) => !RegExp(r'[1-9]').hasMatch(normalized);

const _msgAmountEmpty = 'Escribe un importe.';
const _msgAmountInvalid =
    'Importe no válido. Usa solo números, por ejemplo 1299.50.';
const _msgAmountZero = 'El importe debe ser mayor que cero.';
const _msgIntegerInvalid = 'Escribe un número entero mayor que cero.';

String? _requiredAmount(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return _msgAmountEmpty;
  final n = normalizeAmount(text);
  if (n == null) return _msgAmountInvalid;
  if (_isZero(n)) return _msgAmountZero;
  return null;
}

/// Opcional: vacío vale; si se escribe debe ser un importe (el cero sirve).
String? _optionalAmount(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return null;
  return normalizeAmount(text) == null ? _msgAmountInvalid : null;
}

String? _positiveInteger(String? value) {
  final n = int.tryParse((value ?? '').trim());
  return n == null || n <= 0 ? _msgIntegerInvalid : null;
}

String? _optionalAmountValue(TextEditingController c) {
  final text = c.text.trim();
  return text.isEmpty ? null : normalizeAmount(text);
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({
    required this.title,
    required this.formKey,
    required this.children,
    required this.onSubmit,
  });

  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              ...children,
              const SizedBox(height: 16),
              Semantics(
                button: true,
                label: 'Enviar al asesor',
                child: FilledButton(
                  onPressed: onSubmit,
                  child: const Text('Enviar al asesor'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _textField({
  required String label,
  required TextEditingController controller,
  String? Function(String?)? validator,
  bool number = false,
  bool integer = false,
  TextInputAction action = TextInputAction.next,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      validator: validator,
      textInputAction: action,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : integer
          ? TextInputType.number
          : TextInputType.text,
      inputFormatters: integer
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );
}

/// Hoja inferior para revisar una compra en abonos. Devuelve un
/// [AdvisorForm] (con `Navigator.pop`) o nada si se cierra.
class AdvisorStoreFormSheet extends StatefulWidget {
  const AdvisorStoreFormSheet({super.key});

  @override
  State<AdvisorStoreFormSheet> createState() => _AdvisorStoreFormSheetState();
}

class _AdvisorStoreFormSheetState extends State<AdvisorStoreFormSheet> {
  static const _periodicities = {
    'semanal': 'Semanal',
    'quincenal': 'Quincenal',
    'mensual': 'Mensual',
    'diario': 'Diario',
  };

  final _formKey = GlobalKey<FormState>();
  final _product = TextEditingController();
  final _cash = TextEditingController();
  final _down = TextEditingController();
  final _payment = TextEditingController();
  final _count = TextEditingController();
  final _initialFee = TextEditingController();
  final _periodicFee = TextEditingController();
  String _periodicity = 'semanal';

  @override
  void dispose() {
    for (final c in [
      _product,
      _cash,
      _down,
      _payment,
      _count,
      _initialFee,
      _periodicFee,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final product = _product.text.trim();
    Navigator.of(context).pop(
      AdvisorForm.store(
        product: product.isEmpty ? null : product,
        cashPrice: normalizeAmount(_cash.text)!,
        downPayment: _optionalAmountValue(_down),
        payment: normalizeAmount(_payment.text)!,
        periodicity: _periodicity,
        numberOfPayments: int.parse(_count.text.trim()),
        initialFee: _optionalAmountValue(_initialFee),
        periodicFee: _optionalAmountValue(_periodicFee),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Compra en abonos',
      formKey: _formKey,
      onSubmit: _submit,
      children: [
        _textField(label: 'Producto (opcional)', controller: _product),
        _textField(
          label: 'Precio de contado',
          controller: _cash,
          validator: _requiredAmount,
          number: true,
        ),
        _textField(
          label: 'Enganche (opcional)',
          controller: _down,
          validator: _optionalAmount,
          number: true,
        ),
        _textField(
          label: 'Abono',
          controller: _payment,
          validator: _requiredAmount,
          number: true,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: _periodicity,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Periodicidad',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final e in _periodicities.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: (v) => setState(() => _periodicity = v ?? _periodicity),
          ),
        ),
        _textField(
          label: 'Número de pagos',
          controller: _count,
          validator: _positiveInteger,
          integer: true,
        ),
        _textField(
          label: 'Comisión inicial (opcional)',
          controller: _initialFee,
          validator: _optionalAmount,
          number: true,
        ),
        _textField(
          label: 'Comisión periódica (opcional)',
          controller: _periodicFee,
          validator: _optionalAmount,
          number: true,
          action: TextInputAction.done,
        ),
      ],
    );
  }
}

/// Hoja inferior para revisar una oferta de préstamo.
class AdvisorLoanFormSheet extends StatefulWidget {
  const AdvisorLoanFormSheet({super.key});

  @override
  State<AdvisorLoanFormSheet> createState() => _AdvisorLoanFormSheetState();
}

class _AdvisorLoanFormSheetState extends State<AdvisorLoanFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _lender = TextEditingController();
  final _legal = TextEditingController();
  final _offered = TextEditingController();
  final _deposited = TextEditingController();
  final _total = TextEditingController();
  final _days = TextEditingController();
  bool _asksAdvance = false;
  bool _asksContacts = false;
  bool _asksPhotos = false;
  bool _pressure = false;

  @override
  void dispose() {
    for (final c in [_lender, _legal, _offered, _deposited, _total, _days]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final legal = _legal.text.trim();
    Navigator.of(context).pop(
      AdvisorForm.loan(
        lenderName: _lender.text.trim(),
        legalName: legal.isEmpty ? null : legal,
        offeredAmount: normalizeAmount(_offered.text)!,
        depositedAmount: normalizeAmount(_deposited.text)!,
        totalToPay: normalizeAmount(_total.text)!,
        termDays: int.parse(_days.text.trim()),
        asksAdvance: _asksAdvance,
        asksContacts: _asksContacts,
        asksPhotos: _asksPhotos,
        pressure: _pressure,
      ),
    );
  }

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: value,
        onChanged: (v) => setState(() => onChanged(v)),
      );

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: 'Oferta de préstamo',
      formKey: _formKey,
      onSubmit: _submit,
      children: [
        _textField(
          label: 'Nombre comercial',
          controller: _lender,
          validator: (v) =>
              (v ?? '').trim().isEmpty ? 'Escribe el nombre comercial.' : null,
        ),
        _textField(label: 'Razón social (opcional)', controller: _legal),
        _textField(
          label: 'Monto ofrecido',
          controller: _offered,
          validator: _requiredAmount,
          number: true,
        ),
        _textField(
          label: 'Monto depositado',
          controller: _deposited,
          validator: _requiredAmount,
          number: true,
        ),
        _textField(
          label: 'Total a pagar',
          controller: _total,
          validator: _requiredAmount,
          number: true,
        ),
        _textField(
          label: 'Plazo en días',
          controller: _days,
          validator: _positiveInteger,
          integer: true,
          action: TextInputAction.done,
        ),
        _switch('Piden un anticipo', _asksAdvance, (v) => _asksAdvance = v),
        _switch(
          'Piden acceso a contactos',
          _asksContacts,
          (v) => _asksContacts = v,
        ),
        _switch('Piden fotos o archivos', _asksPhotos, (v) => _asksPhotos = v),
        _switch('Presionan con urgencia', _pressure, (v) => _pressure = v),
      ],
    );
  }
}
