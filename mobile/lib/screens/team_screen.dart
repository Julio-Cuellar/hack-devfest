import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api_client.dart';
import '../grants.dart';
import '../models.dart';
import '../widgets/labels.dart';
import '../widgets/permission_picker.dart';
import 'invite_screen.dart';

/// Equipo de la empresa (solo el dueño): miembros, invitaciones y permisos.
/// El servidor decide: aquí solo se muestra lo que responde.
class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  TeamOverview? _team;
  String? _error;
  bool _loading = true;
  bool _busy = false;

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
      final team = await widget.api.team();
      if (!mounted) return;
      setState(() => _team = team);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'No se pudo cargar el equipo.');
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
  /// con error muestra su mensaje y refresca la lista. Devuelve true si
  /// terminó bien.
  Future<bool> _run(Future<void> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    var ok = false;
    try {
      await action();
      ok = true;
    } on ApiException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('No se pudo completar la operación. Intenta de nuevo.');
    }
    if (mounted) setState(() => _busy = false);
    if (mounted) await _load();
    return ok;
  }

  Future<void> _invite() async {
    if (_busy) return;
    final invitation = await Navigator.of(context).push<TeamInvitation>(
      MaterialPageRoute(builder: (_) => InviteScreen(api: widget.api)),
    );
    if (!mounted || invitation == null) return;
    // El código vive solo en este diálogo: al cerrarlo ya no existe en la app.
    final code = invitation.code;
    if (code != null && code.isNotEmpty) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _CodeDialog(code: code, email: invitation.email),
      );
    }
    if (mounted) await _load();
  }

  Future<void> _editPermissions(TeamMember member) async {
    final result = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _PermissionsDialog(member: member),
    );
    if (result == null) return;
    final ok = await _run(
      () =>
          widget.api.updateMemberPermissions(member.id, Grants.ordered(result)),
    );
    if (ok) _snack('Permisos actualizados');
  }

  Future<void> _remove(TeamMember member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Quitar a ${member.displayName}'),
        content: const Text(
          'Perderá el acceso a la empresa y se cerrarán sus sesiones.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await _run(() => widget.api.removeMember(member.id));
    if (ok) _snack('Miembro quitado');
  }

  Future<void> _revoke(TeamInvitation invitation) async {
    final ok = await _run(() => widget.api.revokeInvitation(invitation.id));
    if (ok) _snack('Invitación revocada');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Equipo')),
      floatingActionButton: _team == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _busy ? null : _invite,
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Invitar'),
            ),
      body: _body(),
    );
  }

  Widget _body() {
    final team = _team;
    if (team == null) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(
                _error ?? 'No se pudo cargar el equipo.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'No se pudo actualizar: $_error',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          Semantics(
            header: true,
            child: Text('Miembros', style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          for (final m in team.members)
            _MemberCard(
              member: m,
              busy: _busy,
              onEdit: () => _editPermissions(m),
              onRemove: () => _remove(m),
            ),
          const SizedBox(height: 16),
          Semantics(
            header: true,
            child: Text('Invitaciones', style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          if (team.invitations.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text('No hay invitaciones.'),
            ),
          for (final i in team.invitations)
            _InvitationCard(
              invitation: i,
              busy: _busy,
              onRevoke: () => _revoke(i),
            ),
        ],
      ),
    );
  }
}

/// Área táctil mínima de 48 dp para los botones de icono.
const _touchTarget = BoxConstraints(minWidth: 48, minHeight: 48);

/// Permisos como etiquetas; «Todos» para el dueño.
class _GrantChips extends StatelessWidget {
  const _GrantChips({required this.grants, this.all = false});

  final Set<String> grants;
  final bool all;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (all) {
      return Text('Todos los permisos', style: theme.textTheme.bodyMedium);
    }
    if (grants.isEmpty) {
      return Text('Sin permisos', style: theme.textTheme.bodyMedium);
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final g in Grants.ordered(grants))
          Chip(
            label: Text(Grants.label(g)),
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.busy,
    required this.onEdit,
    required this.onRemove,
  });

  final TeamMember member;
  final bool busy;
  final VoidCallback onEdit, onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canManage = !member.isOwner && member.active;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        member.email,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (canManage) ...[
                  IconButton(
                    tooltip: 'Editar permisos de ${member.displayName}',
                    icon: const Icon(Icons.tune),
                    constraints: _touchTarget,
                    onPressed: busy ? null : onEdit,
                  ),
                  IconButton(
                    tooltip: 'Quitar a ${member.displayName}',
                    icon: const Icon(Icons.person_remove_outlined),
                    constraints: _touchTarget,
                    onPressed: busy ? null : onRemove,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  roleLabel(member.role),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                if (!member.active)
                  Text(
                    'Deshabilitado',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _GrantChips(
                grants: member.permissions,
                all: member.isOwner,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InvitationCard extends StatelessWidget {
  const _InvitationCard({
    required this.invitation,
    required this.busy,
    required this.onRevoke,
  });

  final TeamInvitation invitation;
  final bool busy;
  final VoidCallback onRevoke;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        invitation.email,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        invitationStatusLabel(invitation.status),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: invitation.isPending
                              ? theme.colorScheme.primary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (invitation.isPending)
                        Text(
                          'Vence el ${formatDay(invitation.expiresAt)}',
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                if (invitation.isPending)
                  IconButton(
                    tooltip: 'Revocar invitación de ${invitation.email}',
                    icon: const Icon(Icons.link_off),
                    constraints: _touchTarget,
                    onPressed: busy ? null : onRevoke,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _GrantChips(grants: invitation.permissions),
            ),
          ],
        ),
      ),
    );
  }
}

/// Muestra el código de una invitación recién creada. Es la única vez: el
/// servidor no vuelve a entregarlo.
class _CodeDialog extends StatefulWidget {
  const _CodeDialog({required this.code, required this.email});

  final String code, email;

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Código de invitación'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Para ${widget.email}', style: theme.textTheme.bodyMedium),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                widget.code,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                'Este código no se vuelve a mostrar. Compártelo solo con la '
                'persona invitada.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: _copy,
              icon: Icon(_copied ? Icons.check : Icons.copy),
              label: Text(_copied ? 'Código copiado' : 'Copiar código'),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Listo'),
        ),
      ],
    );
  }
}

class _PermissionsDialog extends StatefulWidget {
  const _PermissionsDialog({required this.member});

  final TeamMember member;

  @override
  State<_PermissionsDialog> createState() => _PermissionsDialogState();
}

class _PermissionsDialogState extends State<_PermissionsDialog> {
  late Set<String> _selected = {
    for (final g in Grants.all)
      if (widget.member.permissions.contains(g)) g,
  };

  /// Permisos que esta versión de la app no conoce: se conservan al guardar.
  late final Set<String> _unknown = {
    for (final g in widget.member.permissions)
      if (!Grants.all.contains(g)) g,
  };

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Permisos de ${widget.member.displayName}'),
      scrollable: true,
      content: PermissionPicker(
        selected: _selected,
        onChanged: (v) => setState(() => _selected = v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop({..._selected, ..._unknown}),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}
