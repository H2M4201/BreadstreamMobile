import 'package:material_ui/material_ui.dart';

import '../../../components/ui/confirm_dialog.dart';
import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../misc/hls_player.dart';
import '../../../theme/palette.dart';
import '../../../types/session.dart';
import '../../../utils/format.dart';
import '../hooks/elapsed.dart';

class LiveStreamView extends StatefulWidget {
  const LiveStreamView({
    super.key,
    required this.session,
    required this.hlsUrl,
    required this.outputHlsUrl,
    required this.onNeedsFreshUrl,
    required this.onStopNow,
  });

  final ActiveSession session;
  final String hlsUrl;

  /// Delayed output preview; empty unless the stream has a delay.
  final String outputHlsUrl;
  final VoidCallback onNeedsFreshUrl;
  final Future<void> Function() onStopNow;

  @override
  State<LiveStreamView> createState() => _LiveStreamViewState();
}

class _LiveStreamViewState extends State<LiveStreamView> {
  bool _output = true;

  Future<void> _stopNow() async {
    final ok = await confirm(
      context,
      title: t('Stop the delayed stream now?'),
      body: t('The rest of the held footage is discarded and the stream ends.'),
      tone: ConfirmTone.danger,
      confirmLabel: t('Stop now'),
    );
    if (ok) await widget.onStopNow();
  }

  Widget _stat(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    spacing: 3,
    children: [Muted(label, size: 11), Strong(value, maxLines: 1)],
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final delayOn = s.delaySeconds > 0;
    final finishing = delayOn && s.delayFinishing;
    final showOutput = delayOn && _output;
    final src = showOutput ? widget.outputHlsUrl : widget.hlsUrl;
    Widget placeholder(String text) => ColoredBox(
      color: Colors.black,
      child: Center(child: Muted(text, color: darkScheme.textMuted)),
    );
    return Gap(
      gap: 12,
      children: [
        if (s.emergencyDegraded)
          InlineAlert(
            t('Emergency video unavailable. Replaying the last captured frames.'),
            color: context.c.warning,
          ),
        if (delayOn)
          Segments(
            expand: true,
            options: [(false, t('Input')), (true, t('Output (delayed)'))],
            value: _output,
            onChanged: (v) => setState(() => _output = v),
          ),
        ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: finishing && !showOutput
                ? placeholder(t('No signal from source'))
                : src.isEmpty
                ? placeholder(t('Preview not available'))
                : HLSPlayer(src: src, live: true, muted: true, onNeedsFreshUrl: widget.onNeedsFreshUrl),
          ),
        ),
        if (finishing && showOutput)
          Panel(
            padding: const EdgeInsets.all(12),
            child: Gap(
              gap: 8,
              children: [
                Strong(t('Ends in {0}', {'0': formatSpan(s.delayRemainingSeconds)}), size: 13),
                BusyButton(
                  label: t('Stop now and discard the rest'),
                  variant: BusyVariant.outlined,
                  onPressed: _stopNow,
                ),
              ],
            ),
          ),
        Panel(
          padding: const EdgeInsets.all(14),
          child: LayoutBuilder(
            builder: (context, box) => Wrap(
              runSpacing: 12,
              children: [
                for (final stat in [
                  Elapsed(startedAt: s.primary?.startedAt, builder: (_, v) => _stat(t('Duration'), v)),
                  _stat(
                    t('Bitrate'),
                    s.currentBitrateKbps > 0 ? '${formatInt(s.currentBitrateKbps.round())} Kbps' : 'N/A',
                  ),
                  _stat(t('Video'), _orNa(s.videoCodec)),
                  _stat(t('Audio'), _orNa(s.audioCodec)),
                  _stat(t('Viewers'), '${s.viewerCount}'),
                  if (delayOn) ...[
                    _stat(t('Delay'), formatSpan(s.delaySeconds)),
                    _stat(t('Holding'), '${formatSpan(s.delayHeldSeconds)} / ${formatSpan(s.delaySeconds)}'),
                  ],
                ])
                  SizedBox(width: box.maxWidth / 3, child: stat),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _orNa(String? v) => v == null || v.isEmpty ? 'N/A' : v;
}
