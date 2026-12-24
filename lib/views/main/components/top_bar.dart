import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../hooks/elapsed.dart';

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.projectName,
    required this.isLive,
    required this.startedAt,
    required this.autoRecordEnabled,
    required this.onAutoRecordToggle,
    required this.recording,
    required this.onOpenSettings,
  });

  final String projectName;
  final bool isLive, autoRecordEnabled;
  final String? startedAt;
  final ValueChanged<bool> onAutoRecordToggle;

  /// Shown while live, when auto-record can no longer be changed.
  final Widget recording;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      height: 54,
      padding: const EdgeInsets.only(left: 16, right: 4),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.surfaceBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Strong(projectName, size: 15, maxLines: 1),
                if (isLive)
                  Row(
                    spacing: 6,
                    children: [
                      Dot(c.live, size: 7),
                      Text(
                        t('LIVE'),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.live),
                      ),
                      Elapsed(startedAt: startedAt, builder: (_, v) => Muted(v, size: 12)),
                    ],
                  ),
              ],
            ),
          ),
          if (isLive)
            recording
          else ...[
            Muted(t('Auto-record'), size: 12),
            Transform.scale(
              scale: 0.75,
              child: Semantics(
                label: t('Auto-record'),
                child: Switch(value: autoRecordEnabled, onChanged: onAutoRecordToggle),
              ),
            ),
          ],
          IconButton(
            tooltip: t('Open project settings'),
            onPressed: onOpenSettings,
            icon: Icon(Icons.settings, size: 20, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

class RecordingControl extends StatelessWidget {
  const RecordingControl({
    super.key,
    required this.active,
    required this.startedAt,
    required this.busy,
    required this.onStart,
    required this.onStop,
  });

  final bool active, busy;

  /// Unknown for the first seconds: the recorder takes a moment to anchor its
  /// start time, and a frozen 00:00 would read as a stuck timer.
  final String? startedAt;
  final VoidCallback onStart, onStop;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Tooltip(
      message: active ? t('Stop recording') : t('Start recording'),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: active ? c.danger : c.surfaceHover,
          foregroundColor: active ? Colors.white : c.text,
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        onPressed: busy ? null : (active ? onStop : onStart),
        icon: Icon(active ? Icons.stop : Icons.fiber_manual_record, size: 16, color: active ? null : c.danger),
        label: !active
            ? Text(t('Record'))
            : (startedAt ?? '').isEmpty
            ? Text(t('Recording'))
            : Elapsed(startedAt: startedAt, builder: (_, v) => Text(v)),
      ),
    );
  }
}
