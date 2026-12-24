import 'package:material_ui/material_ui.dart';

import '../../../components/server_select.dart';
import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/media.dart';
import '../../../types/session.dart';
import '../../../utils/format.dart';

/// once | duration | forever
typedef LoopOptions = ({String loopMode, int? loopDurationSeconds});

class SourcePanel extends StatefulWidget {
  const SourcePanel({
    super.key,
    required this.vodInput,
    required this.selectedVod,
    required this.onClearVod,
    required this.primary,
    required this.backup,
    required this.servers,
    required this.playoutServer,
    required this.onPlayoutServerChange,
    required this.playoutActive,
    required this.onLiveNow,
    required this.onSchedule,
    required this.onStopPlayout,
  });

  final bool vodInput, playoutActive;
  final VodAsset? selectedVod;
  final VoidCallback onClearVod, onSchedule;
  final IngressEndpoint? primary, backup;
  final List<DataPlane> servers;
  final String playoutServer;
  final ValueChanged<String> onPlayoutServerChange;
  final Future<void> Function(LoopOptions) onLiveNow;
  final Future<void> Function() onStopPlayout;

  @override
  State<SourcePanel> createState() => _SourcePanelState();
}

class _SourcePanelState extends State<SourcePanel> {
  String _loopMode = 'once';
  int _minutes = 60;

  Widget _status(String label, IngressEndpoint? info) {
    final c = context.c;
    return Gap(
      gap: 4,
      children: [
        Muted(label, size: 12),
        Panel(
          radius: 8,
          color: c.bg,
          padding: const EdgeInsets.all(10),
          borderColor: info == null ? null : c.success.withValues(alpha: 0.27),
          child: Row(
            spacing: 10,
            children: [
              Dot(info == null ? c.textFaint : c.success),
              Expanded(
                child: info == null
                    ? Muted(t('Waiting for source…'), size: 12, italic: true)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Strong(info.edgeNode, size: 12, mono: true, maxLines: 1),
                          Muted('${info.protocol} · ${formatInt(info.bitrateKbps)} Kbps', size: 11),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final vod = widget.selectedVod;
    return Gap(
      gap: 10,
      children: [
        Row(
          children: [
            SectionLabel(t('Source')),
            const Spacer(),
            Muted(widget.vodInput ? t('VOD') : t('Live Source'), size: 12),
          ],
        ),
        if (!widget.vodInput) ...[
          _status(t('Primary'), widget.primary),
          _status(t('Backup'), widget.backup),
        ] else ...[
          Panel(
            radius: 8,
            color: c.bg,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            borderColor: vod == null ? null : c.accent.withValues(alpha: 0.33),
            child: Row(
              spacing: 10,
              children: [
                Dot(vod == null ? c.textFaint : c.accent),
                Expanded(
                  child: vod == null
                      ? Muted(t('Select a file in the main view'), size: 12, italic: true)
                      : Strong(vod.name, size: 13, maxLines: 1),
                ),
                if (vod != null)
                  IconButton(
                    tooltip: t('Clear selection'),
                    visualDensity: VisualDensity.compact,
                    onPressed: widget.onClearVod,
                    icon: Icon(Icons.close, size: 16, color: c.textMuted),
                  ),
              ],
            ),
          ),
          Gap(
            gap: 4,
            children: [
              Muted(t('Play on'), size: 12),
              ServerSelect(
                value: widget.playoutServer,
                onChanged: widget.onPlayoutServerChange,
                servers: widget.servers,
                autoLabel: t('Follow primary server'),
              ),
            ],
          ),
          Gap(
            gap: 4,
            children: [
              Muted(t('Loop'), size: 12),
              Segments(
                expand: true,
                options: [('once', t('Once')), ('forever', t('Forever')), ('duration', t('Timed'))],
                value: _loopMode,
                onChanged: (v) => setState(() => _loopMode = v),
              ),
            ],
          ),
          if (_loopMode == 'duration')
            Field(
              label: t('Minutes'),
              number: true,
              initial: '$_minutes',
              onChanged: (v) => _minutes = (int.tryParse(v) ?? 1).clamp(1, 1 << 31),
            ),
          if (widget.playoutActive)
            BusyButton(
              label: t('Stop VOD'),
              icon: Icons.stop,
              color: c.danger,
              onPressed: widget.onStopPlayout,
            )
          else
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: BusyButton(
                    label: t('Live Now'),
                    icon: Icons.play_arrow,
                    onPressed: vod == null
                        ? null
                        : () => widget.onLiveNow((
                            loopMode: _loopMode,
                            loopDurationSeconds: _loopMode == 'duration' ? _minutes * 60 : null,
                          )),
                  ),
                ),
                Expanded(
                  child: BusyButton(
                    label: t('Schedule'),
                    icon: Icons.calendar_month,
                    variant: BusyVariant.outlined,
                    onPressed: vod == null ? null : widget.onSchedule,
                  ),
                ),
              ],
            ),
        ],
      ],
    );
  }
}
