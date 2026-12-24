import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/media.dart';
import '../../../utils/format.dart';
import 'source_panel.dart';

class SchedulePlayoutDialog extends StatefulWidget {
  const SchedulePlayoutDialog({super.key, required this.vod, required this.onSchedule});

  final VodAsset vod;
  final void Function(DateTime start, LoopOptions loop) onSchedule;

  @override
  State<SchedulePlayoutDialog> createState() => _SchedulePlayoutDialogState();
}

class _SchedulePlayoutDialogState extends State<SchedulePlayoutDialog> {
  DateTime _at = DateTime.now().add(const Duration(hours: 1));
  String _loopMode = 'once';
  int _minutes = 60;

  Future<void> _pick() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _at.isBefore(now) ? now : _at,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (time == null || !mounted) return;
    setState(() => _at = DateTime(day.year, day.month, day.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final past = _at.isBefore(DateTime.now().subtract(const Duration(minutes: 1)));
    return AppDialog(
      title: t('Schedule VOD Playout'),
      actions: [
        const CancelButton(),
        FilledButton(
          onPressed: past || (_loopMode == 'duration' && _minutes < 1)
              ? null
              : () {
                  Navigator.pop(context);
                  widget.onSchedule(_at, (
                    loopMode: _loopMode,
                    loopDurationSeconds: _loopMode == 'duration' ? _minutes * 60 : null,
                  ));
                },
          child: Text(t('Schedule')),
        ),
      ],
      child: Gap(
        gap: 8,
        children: [
          SectionLabel(t('Selected file')),
          Strong(widget.vod.name),
          const SizedBox(height: 4),
          SectionLabel(t('Start time')),
          Panel(
            radius: 9,
            color: context.c.bg,
            borderColor: past ? context.c.danger : null,
            padding: const EdgeInsets.all(12),
            onTap: _pick,
            child: Row(
              children: [
                Expanded(child: Text(formatDateTime(_at.toIso8601String()))),
                Icon(Icons.calendar_month, size: 18, color: context.c.textMuted),
              ],
            ),
          ),
          const SizedBox(height: 4),
          SectionLabel(t('Loop mode')),
          RadioGroup<String>(
            groupValue: _loopMode,
            onChanged: (v) => setState(() => _loopMode = v!),
            child: Column(
              children: [
                for (final (id, label) in [
                  ('once', t('Play once')),
                  ('duration', t('Loop for duration')),
                  ('forever', t('Loop forever')),
                ])
                  RadioListTile(value: id, title: Text(label), dense: true, contentPadding: EdgeInsets.zero),
              ],
            ),
          ),
          if (_loopMode == 'duration')
            Field(
              label: t('Duration (minutes)'),
              number: true,
              initial: '$_minutes',
              onChanged: (v) => setState(() => _minutes = int.tryParse(v) ?? 0),
            ),
        ],
      ),
    );
  }
}
