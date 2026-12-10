import 'package:flutter/material.dart';

/// Posiciones que difieren entre [a] y [b], sin distinguir mayúsculas (como
/// el servidor). Los caracteres sobrantes de la cadena más larga cuentan como
/// distintos. Devuelve una máscara por cadena.
(List<bool>, List<bool>) destinationDiffMask(String a, String b) {
  final la = a.toLowerCase();
  final lb = b.toLowerCase();
  final maskA = List<bool>.filled(a.length, false);
  final maskB = List<bool>.filled(b.length, false);
  final n = a.length > b.length ? a.length : b.length;
  for (var i = 0; i < n; i++) {
    final same = i < a.length && i < b.length && la[i] == lb[i];
    if (same) continue;
    if (i < a.length) maskA[i] = true;
    if (i < b.length) maskB[i] = true;
  }
  return (maskA, maskB);
}

/// Número de posiciones distintas entre [a] y [b] (ver [destinationDiffMask]).
int destinationDifferences(String a, String b) {
  final n = a.length > b.length ? a.length : b.length;
  final (maskA, maskB) = destinationDiffMask(a, b);
  var count = 0;
  for (var i = 0; i < n; i++) {
    if ((i < maskA.length && maskA[i]) || (i < maskB.length && maskB[i])) {
      count++;
    }
  }
  return count;
}

/// Dos direcciones una bajo otra, con los caracteres que difieren resaltados
/// (fondo y negrita, no solo color).
class DestinationDiff extends StatelessWidget {
  const DestinationDiff({
    super.key,
    required this.expected,
    required this.actual,
    this.expectedLabel = 'Destino registrado',
    this.actualLabel = 'Destino solicitado',
  });

  final String expected, actual, expectedLabel, actualLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (maskE, maskA) = destinationDiffMask(expected, actual);
    final count = destinationDifferences(expected, actual);
    final same = count == 0;
    final summary = same
        ? 'Coinciden'
        : count == 1
        ? '1 carácter distinto'
        : '$count caracteres distintos';
    final fg = same ? scheme.onSurfaceVariant : scheme.onErrorContainer;
    return Semantics(
      container: true,
      label: '$summary entre $expectedLabel y $actualLabel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _line(context, expectedLabel, expected, maskE),
          const SizedBox(height: 8),
          _line(context, actualLabel, actual, maskA),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Row(
              children: [
                Icon(
                  same
                      ? Icons.check_circle_outline
                      : Icons.warning_amber_rounded,
                  size: 18,
                  color: same ? scheme.primary : scheme.error,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    summary,
                    style: TextStyle(color: fg, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(
    BuildContext context,
    String label,
    String value,
    List<bool> mask,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const base = TextStyle(fontFamily: 'monospace', fontSize: 13);
    final highlight = base.copyWith(
      fontWeight: FontWeight.bold,
      backgroundColor: scheme.errorContainer,
      color: scheme.onErrorContainer,
    );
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
          Text(label, style: theme.textTheme.labelMedium),
          const SizedBox(height: 4),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SelectableText.rich(
              TextSpan(
                style: base,
                children: [
                  for (var i = 0; i < value.length; i++)
                    TextSpan(text: value[i], style: mask[i] ? highlight : null),
                ],
              ),
              style: base,
            ),
          ),
        ],
      ),
    );
  }
}
