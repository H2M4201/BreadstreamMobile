import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../components/copy_field.dart';
import '../../../components/server_select.dart';
import '../../../components/ui/confirm_dialog.dart';
import '../../../components/ui/widgets.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/media.dart';
import '../../../types/project.dart';
import '../../../utils/plan.dart';

String ingestUrl(DataPlane? dp, String protocol) => switch (protocol) {
  'rtmp' => dp?.publicRtmpUrl ?? '',
  'rtmps' => dp?.publicRtmpsUrl ?? '',
  'srt' => dp?.publicSrtUrl ?? '',
  _ => '',
};

/// The credential the encoder sends: SRT carries it inside a stream id.
String ingestKey(String streamKey, String protocol) =>
    protocol == 'srt' ? '#!::r=$streamKey,m=publish' : streamKey;

class LiveSourcePanel extends StatefulWidget {
  const LiveSourcePanel({
    super.key,
    required this.projectId,
    required this.streamKey,
    required this.servers,
    required this.selectedServer,
    required this.onServerChange,
    required this.onStreamKeyRotated,
    required this.planTier,
    this.livePrimaryServerId,
  });

  final String projectId, streamKey, selectedServer, planTier;
  final List<DataPlane> servers;
  final ValueChanged<String> onServerChange;
  final ValueChanged<RotatedKey> onStreamKeyRotated;

  /// Data-plane id of the live primary ingress; disabled as a backup target.
  final String? livePrimaryServerId;

  @override
  State<LiveSourcePanel> createState() => _LiveSourcePanelState();
}

class _LiveSourcePanelState extends State<LiveSourcePanel> {
  bool _backup = false;
  String _proto = 'rtmp', _backupServer = '';

  DataPlane? _server(String id) => widget.servers.where((s) => s.id == id).firstOrNull;

  Future<void> _rotate() async {
    final ok = await confirm(
      context,
      title: t('Rotate stream key? Active streams will be disconnected.'),
      tone: ConfirmTone.warning,
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    try {
      final key = await context.api.rotateStreamKey(widget.projectId);
      if (mounted) widget.onStreamKeyRotated(key);
    } catch (_) {
      notify.error(t('Something went wrong'));
    }
  }

  List<Widget> _connection(DataPlane? dp, {VoidCallback? onRotate}) => [
    CopyField(label: '${_proto.toUpperCase()} ${t('URL')}', value: ingestUrl(dp, _proto)),
    CopyField(
      label: _proto == 'srt' ? t('Stream ID') : t('Stream key'),
      value: ingestKey(widget.streamKey, _proto),
      showEye: true,
      onRefresh: onRotate,
    ),
    if (_proto == 'srt' && (dp?.srtPassphrase ?? '').isNotEmpty)
      CopyField(label: t('Passphrase'), value: dp!.srtPassphrase!, showEye: true),
  ];

  @override
  Widget build(BuildContext context) {
    final srtAllowed = planSupportsSRT(widget.planTier);
    final live = widget.livePrimaryServerId;
    return Gap(
      gap: 16,
      children: [
        Gap(
          gap: 4,
          children: [
            Strong(t('Connect your encoder'), size: 19),
            Muted(t('Use these settings to connect your streaming software (OBS, vMix, etc.)')),
          ],
        ),
        Segments(
          expand: true,
          options: [
            ('rtmp', 'RTMP'),
            ('rtmps', 'RTMPS'),
            ('srt', srtAllowed ? 'SRT (BETA)' : 'SRT 🔒'),
          ],
          value: _proto,
          onChanged: (v) => setState(() => _proto = v),
        ),
        Panel(
          child: _proto == 'srt' && !srtAllowed
              ? Column(
                  spacing: 10,
                  children: [
                    Icon(Icons.lock, size: 28, color: context.c.textMuted),
                    Strong(t("SRT ingest isn't available on your plan"), align: TextAlign.center),
                    Muted(
                      t('SRT input is included on Standard and higher. Upgrade to push your stream over SRT.'),
                      align: TextAlign.center,
                    ),
                    FilledButton(onPressed: () => context.go('/billing'), child: Text(t('Upgrade plan'))),
                  ],
                )
              : Gap(
                  gap: 14,
                  children: [
                    Segments(
                      expand: true,
                      options: [(false, t('Primary')), (true, t('Backup'))],
                      value: _backup,
                      onChanged: (v) => setState(() => _backup = v),
                    ),
                    Gap(
                      gap: 4,
                      children: [
                        Muted(t('Server'), size: 12),
                        if (!_backup)
                          ServerSelect(
                            value: widget.selectedServer,
                            onChanged: widget.onServerChange,
                            servers: widget.servers,
                          )
                        else
                          ServerSelect(
                            value: _backupServer,
                            onChanged: (v) => setState(() => _backupServer = v),
                            servers: widget.servers,
                            disabledServerIds: [widget.selectedServer, ?live],
                            disabledLabel: t('Primary'),
                          ),
                      ],
                    ),
                    if (!_backup)
                      ..._connection(_server(widget.selectedServer), onRotate: _rotate)
                    // The stream key is shared with the primary, so no rotate button.
                    else if (ingestUrl(_server(_backupServer), _proto).isNotEmpty)
                      ..._connection(_server(_backupServer))
                    else if (_backupServer.isEmpty)
                      Muted(t('Select a backup server to see its ingest URL.'), size: 12),
                  ],
                ),
        ),
        Muted(
          t('Recommended settings: H.264 video, AAC audio, 4500 Kbps max bitrate'),
          size: 12,
          align: TextAlign.center,
        ),
      ],
    );
  }
}
