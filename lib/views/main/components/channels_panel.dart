import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/destination.dart';
import '../../../types/media.dart';
import '../../../types/session.dart';
import '../../destinations/services/services.dart';
import 'edit_destination_dialog.dart';

/// "video/HEVC" → "HEVC".
String shortCodec(String? videoCodec) => (videoCodec ?? '').split('/').last.trim();

/// Maps a session destination status to a label and color. When not live (or
/// without a session destination yet) it reads as "Offline".
({String label, Color color}) destStatusDisplay(
  Palette c, {
  required bool isLive,
  String? status,
  String? videoCodec,
  String? lastError,
}) {
  if (!isLive) return (label: t('Offline'), color: c.textDim);
  switch (status) {
    case 'active':
      return (label: t('Live'), color: c.success);
    case 'reconnecting':
      return (label: t('Reconnecting'), color: c.warning);
    case 'failed':
      // A project link can fail for reasons the user can act on; name them.
      final err = lastError ?? '';
      if (err.contains('target_busy')) return (label: t('Target project is already live'), color: c.danger);
      if (err.contains('link_loop')) return (label: t('This link would create a loop'), color: c.danger);
      if (err.contains('link_permission_revoked')) {
        return (label: t('You no longer manage the target project'), color: c.danger);
      }
      return (label: t('Failed'), color: c.danger);
    case 'pending':
      return (label: t('Connecting'), color: c.textMuted);
    case 'unsupported_codec':
      // The data plane gated this destination because it doesn't accept the
      // stream's codec. Name the ingress video codec when we know it.
      final short = shortCodec(videoCodec);
      return (
        label: short.isEmpty ? t('Codec not supported') : t('{0} not supported', {'0': short}),
        color: c.warning,
      );
    default:
      return (label: t('Offline'), color: c.textDim);
  }
}

class ChannelsPanel extends StatelessWidget {
  const ChannelsPanel({
    super.key,
    required this.source,
    required this.session,
    required this.destinations,
    required this.linkTargets,
    required this.onEdit,
    required this.onAdd,
    required this.onToggle,
    required this.onToggleAll,
  });

  final Widget source;
  final ActiveSession? session;
  final List<ProjectDestination> destinations;
  final List<LinkTarget> linkTargets;
  final ValueChanged<ProjectDestination> onEdit;
  final VoidCallback onAdd;
  final void Function(String id, bool enabled) onToggle;
  final ValueChanged<bool> onToggleAll;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final live = {for (final d in session?.destinations ?? const <SessionDestination>[]) d.id: d};
    final allEnabled = destinations.isNotEmpty && destinations.every((d) => d.isEnabled);
    final readers = session?.readers ?? const <Reader>[];
    return Gap(
      gap: 16,
      children: [
        Panel(padding: const EdgeInsets.all(14), child: source),
        Panel(
          padding: const EdgeInsets.all(14),
          child: Gap(
            gap: 8,
            children: [
              Row(
                children: [
                  Expanded(child: SectionLabel(t('Destinations'))),
                  if (destinations.isNotEmpty) ...[
                    Muted(t('Toggle all'), size: 12),
                    _Toggle(value: allEnabled, label: t('Toggle all'), onChanged: (_) => onToggleAll(!allEnabled)),
                  ],
                ],
              ),
              if (destinations.isEmpty)
                Muted(t('No destinations'), italic: true, align: TextAlign.center),
              for (final d in destinations) _destination(context, d, live[d.id]),
              OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: Text(t('Add destination')),
              ),
            ],
          ),
        ),
        if (session != null)
          Panel(
            padding: const EdgeInsets.all(14),
            child: Gap(
              gap: 8,
              children: [
                SectionLabel('${t('Viewers')}${readers.isEmpty ? '' : ' (${readers.length})'}'),
                if (readers.isEmpty) Muted(t('No active viewers'), size: 12, italic: true),
                for (final r in readers)
                  Row(
                    spacing: 10,
                    children: [
                      Dot(c.success, size: 6),
                      Expanded(child: Strong(r.sourceIp.isEmpty ? 'N/A' : r.sourceIp, size: 13, maxLines: 1)),
                      Muted(
                        '${r.protocol}${r.egressKbps > 0 ? ' / ${r.egressKbps.round()} Kbps' : ''}',
                        size: 11,
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _destination(BuildContext context, ProjectDestination dest, SessionDestination? live) {
    final c = context.c;
    final isActive = session != null && live?.status == 'active';
    final status = destStatusDisplay(
      c,
      isLive: session != null,
      status: live?.status,
      videoCodec: session?.videoCodec,
      lastError: live?.lastError,
    );
    final primary = session?.primary?.dataPlaneId ?? '';
    final sameServer = primary.isNotEmpty && dest.targetDataplaneId == primary;
    return Panel(
      radius: 10,
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
      color: isActive ? c.success.withValues(alpha: 0.05) : c.bg,
      borderColor: isActive ? c.success.withValues(alpha: 0.25) : null,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.surfaceBorder, borderRadius: BorderRadius.circular(8)),
            child: ServiceIcon(dest.serviceId, color: isActive ? c.success : c.textMuted),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Strong(dest.name, size: 13, maxLines: 1, color: isActive ? c.text : c.textMuted),
                if (dest.protocol == 'project') ...[
                  Muted('→ ${linkLabel(dest, linkTargets)}', size: 11, maxLines: 1),
                  Muted(
                    sameServer ? t('Same server') : t('Via network'),
                    size: 10,
                    color: sameServer ? c.accent : null,
                  ),
                ],
                Muted(status.label, size: 11, color: status.color),
              ],
            ),
          ),
          IconButton(
            tooltip: t('Edit destination'),
            onPressed: () => onEdit(dest),
            icon: Icon(Icons.edit, size: 16, color: c.textMuted),
          ),
          _Toggle(value: dest.isEnabled, label: dest.name, onChanged: (v) => onToggle(dest.id, v)),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.value, required this.label, required this.onChanged});

  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: Transform.scale(
      scale: 0.8,
      child: Switch(value: value, activeTrackColor: context.c.success, onChanged: onChanged),
    ),
  );
}
