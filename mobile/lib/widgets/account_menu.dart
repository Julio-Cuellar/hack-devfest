import 'package:flutter/material.dart';

import '../models.dart';
import 'labels.dart';

/// Menú de cuenta de la barra: avatar con iniciales y, al abrirlo, nombre,
/// correo, rol y «Cerrar sesión» (con confirmación breve).
class AccountMenu extends StatelessWidget {
  const AccountMenu({
    super.key,
    required this.user,
    required this.onSignOut,
    this.onOpenTeam,
  });

  final AuthUser user;
  final Future<void> Function() onSignOut;

  /// Si se da, el menú ofrece «Equipo» (solo para el dueño).
  final VoidCallback? onOpenTeam;

  static const _signOutValue = 'sign_out';
  static const _teamValue = 'team';

  /// Iniciales de las dos primeras palabras del nombre (o del correo).
  static String initials(AuthUser user) {
    final words = user.displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final source = words.isNotEmpty ? words : [user.email.trim()];
    final letters = source
        .take(2)
        .map((w) => String.fromCharCode(w.runes.first).toUpperCase())
        .join();
    return letters.isEmpty ? '?' : letters;
  }

  Future<void> _confirmAndSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Quieres cerrar la sesión en este dispositivo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmed == true) await onSignOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;
    return PopupMenuButton<String>(
      tooltip: 'Cuenta de ${user.displayName}',
      position: PopupMenuPosition.under,
      onSelected: (value) {
        if (value == _signOutValue) _confirmAndSignOut(context);
        if (value == _teamValue) onOpenTeam?.call();
      },
      itemBuilder: (_) => [
        // Cabecera informativa: no seleccionable, pero con color de texto
        // normal (los ítems deshabilitados se verían atenuados).
        PopupMenuItem<String>(
          enabled: false,
          child: Semantics(
            container: true,
            label:
                '${user.displayName}, ${user.email}, ${roleLabel(user.role)}',
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: onSurface,
                  ),
                ),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(
                  roleLabel(user.role),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const PopupMenuDivider(),
        if (onOpenTeam != null)
          const PopupMenuItem<String>(
            value: _teamValue,
            child: Row(
              children: [
                Icon(Icons.groups_outlined),
                SizedBox(width: 12),
                Text('Equipo'),
              ],
            ),
          ),
        const PopupMenuItem<String>(
          value: _signOutValue,
          child: Row(
            children: [
              Icon(Icons.logout),
              SizedBox(width: 12),
              Text('Cerrar sesión'),
            ],
          ),
        ),
      ],
      // Destino táctil de 48 x 48 dp con el avatar centrado.
      child: SizedBox(
        width: 48,
        height: 48,
        child: Center(
          child: CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              initials(user),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onPrimaryContainer,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
