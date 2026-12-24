import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../components/ui/confirm_dialog.dart';
import '../../../components/ui/widgets.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/invite_link.dart';
import 'add_member_dialog.dart';
import 'invite_links_dialog.dart';
import 'transfer_ownership_dialog.dart';

class ProjectMembersPanel extends StatefulWidget {
  const ProjectMembersPanel({super.key, required this.projectId, required this.projectName, required this.userRole});

  final String projectId, projectName, userRole;

  @override
  State<ProjectMembersPanel> createState() => _ProjectMembersPanelState();
}

class _ProjectMembersPanelState extends State<ProjectMembersPanel> {
  List<ProjectMember> _members = const [], _pending = const [];
  bool _loading = true;
  String? _savingRole;
  final _roles = <String, String>{};

  bool get _isOwner => widget.userRole == 'owner';
  bool get _canManage => _isOwner || widget.userRole == 'admin';

  @override
  void initState() {
    super.initState();
    unawaited(_fetch());
  }

  Future<void> _fetch() async {
    final api = context.api;
    final id = widget.projectId;
    try {
      final (members, pending) = await (
        api.getProjectMembers(id),
        _canManage
            ? api.getProjectPendingInvites(id).catchError((Object _) => const <ProjectMember>[])
            : Future.value(const <ProjectMember>[]),
      ).wait;
      _members = members;
      _pending = pending;
      _roles.clear();
    } catch (_) {
      // Keeps whatever was listed before.
    }
    if (mounted) setState(() => _loading = false);
  }

  /// Runs a member change; a failure leaves the list as it was and says so.
  Future<bool> _try(Future<void> Function() action) async {
    final notify = context.notify;
    try {
      await action();
      return mounted;
    } catch (_) {
      notify.error(t('Something went wrong'));
      return false;
    }
  }

  Future<void> _changeRole(ProjectMember m, String role) async {
    setState(() => _savingRole = m.userId);
    if (await _try(() => context.api.updateProjectMemberRole(widget.projectId, m.userId, role))) {
      _roles[m.userId] = role;
    }
    if (mounted) setState(() => _savingRole = null);
  }

  Future<void> _remove(ProjectMember m) async {
    if (await _try(() => context.api.removeProjectMember(widget.projectId, m.userId))) {
      setState(() => _members = [..._members]..remove(m));
    }
  }

  Future<void> _cancelInvite(ProjectMember m) async {
    if (await _try(() => context.api.cancelProjectPendingInvite(widget.projectId, m.userId))) {
      setState(() => _pending = [..._pending]..remove(m));
    }
  }

  void _toProjects() {
    final router = GoRouter.of(context);
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.settings is Page);
    router.go('/projects');
  }

  Future<void> _leave() async {
    final ok = await confirm(
      context,
      title: t('Leave Project'),
      body:
          '${t('Are you sure you want to leave "{projectName}"?', {'projectName': widget.projectName})}\n\n'
          '${t('You will lose access to this project and all its resources.')}',
      tone: ConfirmTone.danger,
      confirmLabel: t('Leave'),
    );
    if (ok && mounted && await _try(() => context.api.leaveProject(widget.projectId))) _toProjects();
  }

  Future<void> _transfer() async {
    final newOwner = await showDialog<String>(
      context: context,
      builder: (_) => TransferOwnershipDialog(
        projectName: widget.projectName,
        members: [
          for (final m in _members)
            if (m.role != 'owner') m,
        ],
      ),
    );
    if (newOwner == null || !mounted) return;
    if (await _try(() => context.api.transferProjectOwnership(widget.projectId, newOwner))) _toProjects();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const CenteredSpinner();
    final c = context.c;
    return Gap(
      gap: 14,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (_canManage) ...[
              FilledButton.icon(
                icon: const Icon(Icons.person_add, size: 18),
                label: Text(t('Add member')),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AddMemberDialog(projectId: widget.projectId, onAdded: _fetch),
                ),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.link, size: 18),
                label: Text(t('Invite links')),
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => InviteLinksDialog(projectId: widget.projectId),
                ),
              ),
            ],
            OutlinedButton(
              onPressed: _isOwner ? _transfer : _leave,
              child: Text(_isOwner ? t('Transfer ownership') : t('Leave project')),
            ),
          ],
        ),
        Strong(t('Members ({0})', {'0': _members.length})),
        for (final m in _members) _member(c, m),
        if (_canManage && _pending.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            title: Muted(t('Pending invites ({count})', {'count': _pending.length})),
            children: [
              for (final p in _pending)
                Row(
                  children: [
                    Expanded(child: Text(p.email, style: const TextStyle(fontSize: 13))),
                    Muted(roleLabel(p.role), size: 12),
                    _delete(t('Cancel invite'), () => _cancelInvite(p)),
                  ],
                ),
            ],
          ),
      ],
    );
  }

  Widget _delete(String label, VoidCallback onPressed) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    icon: Icon(Icons.delete_outline, size: 20, color: context.c.textMuted),
  );

  Widget _member(Palette c, ProjectMember m) {
    final role = _roles[m.userId] ?? m.role;
    final editable = _canManage && role != 'owner';
    return Row(
      children: [
        Expanded(child: Text(m.email, style: const TextStyle(fontSize: 13))),
        const SizedBox(width: 8),
        if (editable) ...[
          SizedBox(
            width: 124,
            child: SelectField<String>(
              value: role,
              options: [for (final r in roleOptions) (r, roleLabel(r))],
              onChanged: _savingRole == m.userId ? null : (v) => _changeRole(m, v),
            ),
          ),
          _delete(t('Remove member'), () => _remove(m)),
        ] else
          Muted(roleLabel(role), size: 12, color: role == 'owner' ? c.accent : null),
      ],
    );
  }
}
