import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../i18n.dart';
import 'services/services.dart';

/// SRT has no default port, so the URL must specify one explicitly.
bool srtUrlMissingPort(String rawUrl) {
  final uri = Uri.tryParse(rawUrl.trim());
  return uri == null || uri.host.isEmpty || !uri.hasPort || uri.port == 0;
}

/// Fields for one service. Edits [settings] in place and reports each change.
class ServiceForm extends StatelessWidget {
  const ServiceForm({super.key, required this.def, required this.settings, required this.onChanged});

  final ServiceDef def;
  final ServiceSettings settings;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    ValueChanged<String> edit(void Function(String) set) => (v) {
      set(v);
      onChanged();
    };
    final portMissing = s.url.trim().isNotEmpty && srtUrlMissingPort(s.url);
    return Gap(
      children: switch (def.protocol) {
        'srt' => [
          Field(
            label: t('SRT URL'),
            hint: 'srt://example.com:6000',
            initial: s.url,
            keyboard: TextInputType.url,
            onChanged: edit((v) => s.url = v),
            helper: portMissing ? t('SRT URL must include a port, e.g. srt://example.com:6000') : null,
          ),
          Field(label: t('Stream ID (optional)'), initial: s.srtStreamId, onChanged: edit((v) => s.srtStreamId = v)),
          Field(
            label: t('Passphrase (optional)'),
            initial: s.srtPassphrase,
            secret: true,
            helper: t('Leave blank for an unencrypted SRT connection (10–79 characters if set).'),
            onChanged: edit((v) => s.srtPassphrase = v),
          ),
          Field(
            label: t('Latency (ms)'),
            initial: s.srtLatencyMs,
            number: true,
            helper: t('SRT buffer for recovering lost packets. Default 200ms; raise for lossy/remote networks.'),
            onChanged: edit((v) => s.srtLatencyMs = v),
          ),
        ],
        'hls' => [
          if (def.id == 'youtube-hls')
            Field(
              label: t('Stream key'),
              initial: s.streamKey,
              secret: true,
              showLabel: t('Show stream key'),
              hideLabel: t('Hide stream key'),
              onChanged: edit((v) => s.streamKey = v),
            )
          else ...[
            Field(
              label: t('Upload URL'),
              hint: 'https://upload.example.com/hls/live/stream-id',
              initial: s.url,
              keyboard: TextInputType.url,
              onChanged: edit((v) => s.url = v),
            ),
            Field(
              label: t('Token (optional)'),
              initial: s.streamKey,
              secret: true,
              showLabel: t('Show token'),
              hideLabel: t('Hide token'),
              onChanged: edit((v) => s.streamKey = v),
            ),
            Field(
              label: t('Segment name format (optional)'),
              hint: 'seg_%Y%m%d_%H%M%S_%%04d.ts',
              initial: s.hlsSegmentName,
              helper: t(
                'FFmpeg hls_segment_filename with strftime: %Y %m %d %H %M %S, and %%04d for the segment number. Blank uses seg_<number>.ts.',
              ),
              onChanged: edit((v) => s.hlsSegmentName = v),
            ),
            Field(
              label: t('Playlist name'),
              hint: 'index.m3u8',
              initial: s.hlsPlaylistName,
              helper: t('Blank uses index.m3u8.'),
              onChanged: edit((v) => s.hlsPlaylistName = v),
            ),
          ],
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: Field(
                  label: t('Segment length (s)'),
                  initial: s.hlsSegmentSeconds,
                  number: true,
                  onChanged: edit((v) => s.hlsSegmentSeconds = v),
                ),
              ),
              Expanded(
                child: Field(
                  label: t('Segments in playlist'),
                  initial: s.hlsPlaylistSize,
                  number: true,
                  onChanged: edit((v) => s.hlsPlaylistSize = v),
                ),
              ),
            ],
          ),
        ],
        _ => [
          Field(
            label: t('RTMP URL'),
            hint: 'rtmp://example.com/live',
            initial: s.url,
            enabled: def.urlTemplate.isEmpty,
            keyboard: TextInputType.url,
            helper: s.url.isEmpty ? t('Required') : null,
            onChanged: edit((v) => s.url = v),
          ),
          Field(
            label: t('Stream Key'),
            initial: s.streamKey,
            helper: s.streamKey.isEmpty ? t('Required') : null,
            onChanged: edit((v) => s.streamKey = v),
          ),
        ],
      },
    );
  }
}
