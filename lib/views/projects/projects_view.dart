import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../components/pending_invitations_bell.dart';
import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/project.dart';
import '../../utils/format.dart';
import 'create_project_dialog.dart';

String destinationCountLabel(int n) =>
    n == 1 ? t('1 destination') : t('{0} destinations', {'0': n});

class ProjectsView extends StatefulWidget {
  const ProjectsView({super.key});

  @override
  State<ProjectsView> createState() => _ProjectsViewState();
}

class _ProjectsViewState extends State<ProjectsView> {
  List<Project> _projects = const [];
  bool _loading = true, _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    var failed = false;
    try {
      _projects = await context.api.getProjects('breadstream');
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _error = failed;
      });
    }
  }

  void _retry() {
    setState(() => _loading = true);
    unawaited(_load());
  }

  void _create() => unawaited(
    showDialog<void>(
      context: context,
      builder: (_) => CreateProjectDialog(onCreated: _load),
    ),
  );

  Future<void> _delete(Project p) async {
    final ok = await confirm(
      context,
      title: t('Delete project "{projectName}"?', {'projectName': p.name}),
      body: t('This permanently removes the project, its stream keys, and all destinations. This cannot be undone.'),
      tone: ConfirmTone.danger,
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    try {
      await context.api.deleteProject(p.id);
      notify.success(t('Project deleted'));
      if (mounted) await _load();
    } catch (_) {
      notify.error(t('Failed to delete project'));
    }
  }

  Future<void> _rename(Project p) async {
    final name = await prompt(
      context,
      title: t('Rename project'),
      body: t('Enter a new name for "{0}".', {'0': p.name}),
      defaultValue: p.name,
    );
    if (name == null || name.isEmpty || name == p.name || !mounted) return;
    final notify = context.notify;
    try {
      await context.api.updateProject(p.id, name: name);
      notify.success(t('Project renamed'));
      if (mounted) await _load();
    } catch (_) {
      notify.error(t('Failed to rename project'));
    }
  }

  @override
  Widget build(BuildContext context) => PageBody(
    title: t('Projects'),
    onRefresh: _load,
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        PendingInvitationsBell(onAccepted: _load),
        FilledButton.icon(onPressed: _create, icon: const Icon(Icons.add, size: 18), label: Text(t('New Project'))),
      ],
    ),
    children: [
      PageState(
        loading: _loading,
        error: _error,
        onRetry: _retry,
        isEmpty: _projects.isEmpty,
        empty: EmptyState(
          title: t('No projects yet'),
          body: t('Create your first project to get a stream key and go live in minutes.'),
          actionLabel: t('New Project'),
          onAction: _create,
        ),
        builder: (_) => Gap(children: [for (final p in _projects) _card(p)]),
      ),
    ],
  );

  Widget _card(Project p) {
    final c = context.c;
    final live = p.status == 'live';
    final created = parseDate(p.createdAt);
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
      onTap: () => context.go('/projects/${p.id}'),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Strong(p.name, size: 15),
                Muted(
                  '${destinationCountLabel(p.destinationCount)}'
                  '${created == null ? '' : ' · ${DateFormat.MMMd(i18n.locale).format(created)}'}',
                  size: 12,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (p.product == 'breadplay') ...[Tag('BreadPlay', color: c.accent), const SizedBox(width: 6)],
          Tag(live ? t('Live') : t('Offline'), color: live ? c.success : null),
          PopupMenuButton<VoidCallback>(
            tooltip: t('Actions for {0}', {'0': p.name}),
            icon: Icon(Icons.more_horiz, color: c.textMuted),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(value: () => _rename(p), child: Text(t('Rename'))),
              PopupMenuItem(
                value: () => _delete(p),
                child: Text(t('Delete'), style: TextStyle(color: c.danger)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
