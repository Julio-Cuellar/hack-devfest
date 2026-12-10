import 'package:flutter/material.dart';

import '../grants.dart';

/// Casillas con los seis permisos y su descripción en español. Cada fila mide
/// al menos 48 dp y su lector de pantalla anuncia nombre, descripción y estado.
class PermissionPicker extends StatelessWidget {
  const PermissionPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.enabled = true,
    this.errorText,
  });

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;
  final bool enabled;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final grant in Grants.all)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: selected.contains(grant),
            onChanged: enabled
                ? (on) => onChanged({
                    for (final g in Grants.all)
                      if (g == grant ? on == true : selected.contains(g)) g,
                  })
                : null,
            title: Text(Grants.label(grant)),
            subtitle: Text(Grants.description(grant)),
          ),
        if (errorText != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                errorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
