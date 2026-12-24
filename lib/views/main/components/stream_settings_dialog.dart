import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../types/media.dart';
import '../../../types/project.dart';
import '../hooks/live_session.dart';
import 'disconnect_protection_panel.dart';
import 'project_members_panel.dart';
import 'pull_links_panel.dart';

enum _Tab { protection, pull, members }

class StreamSettingsDialog extends StatefulWidget {
  const StreamSettingsDialog({
    super.key,
    required this.project,
    required this.servers,
    required this.selectedServer,
    required this.live,
  });

  final Project project;
  final List<DataPlane> servers;
  final String selectedServer;
  final LiveSessionController live;

  @override
  State<StreamSettingsDialog> createState() => _StreamSettingsDialogState();
}

class _StreamSettingsDialogState extends State<StreamSettingsDialog> {
  _Tab _tab = _Tab.protection;

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    return AppDialog(
      title: t('Project settings'),
      child: Gap(
        gap: 16,
        children: [
          Segments(
            options: [
              (_Tab.protection, t('Disconnect protection')),
              (_Tab.pull, t('Pull links')),
              (_Tab.members, t('Members')),
            ],
            value: _tab,
            onChanged: (v) => setState(() => _tab = v),
          ),
          switch (_tab) {
            _Tab.protection => DisconnectProtectionPanel(projectId: p.id, userRole: p.role),
            _Tab.pull => ListenableBuilder(
              listenable: widget.live,
              builder: (_, _) => PullLinksPanel(
                projectId: p.id,
                canManage: const ['owner', 'admin', 'editor'].contains(p.role),
                servers: widget.servers,
                selectedServer: widget.selectedServer,
                livePrimaryServerId: widget.live.livePrimaryServerId,
                videoCodec: widget.live.session?.videoCodec,
              ),
            ),
            _Tab.members => ProjectMembersPanel(
              projectId: p.id,
              projectName: p.name,
              userRole: p.role ?? 'viewer',
            ),
          },
        ],
      ),
    );
  }
}
