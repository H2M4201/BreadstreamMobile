import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../components/copy_field.dart';
import '../../../components/ui/widgets.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/media.dart';

String _rtmpPull(String base, String key) {
  if (base.isEmpty) return '';
  final url = Uri.tryParse(base);
  if (url == null || url.host.isEmpty) return '${base.replaceFirst(RegExp(r'/+$'), '')}/play/$key';
  return Uri(
    scheme: url.scheme,
    userInfo: url.userInfo,
    host: url.host,
    port: url.hasPort ? url.port : null,
    path: '/play/$key',
  ).toString();
}

/// SRT uses the URL-safe `read:KEY` stream id: in the `#!::` form the '#'
/// starts a URL fragment, so players would drop the id.
String _srtPull(String base, String key) =>
    base.isEmpty ? '' : '$base${base.contains('?') ? '&' : '?'}streamid=read:$key';

String pullLink(DataPlane? dp, String protocol, String key) {
  if (dp == null || key.isEmpty) return '';
  return switch (protocol) {
    'rtmp' => _rtmpPull(dp.publicRtmpUrl, key),
    'rtmps' => _rtmpPull(dp.publicRtmpsUrl, key),
    'srt' => _srtPull(dp.publicSrtUrl, key),
    _ => '',
  };
}

/// RTMP and RTMPS carry H.264 video only. An unknown codec never blocks: it is
/// only known while the stream is live.
bool rtmpVideoBlocked(String? codec) =>
    codec != null && codec.isNotEmpty && !RegExp(r'h\.?264|avc', caseSensitive: false).hasMatch(codec);

class PullLinksPanel extends StatefulWidget {
  const PullLinksPanel({
    super.key,
    required this.projectId,
    required this.canManage,
    required this.servers,
    required this.selectedServer,
    this.livePrimaryServerId,
    this.videoCodec,
  });

  final String projectId, selectedServer;
  final bool canManage;
  final List<DataPlane> servers;

  /// Links follow the live primary ingress, so they repoint when a backup is
  /// promoted. Null while nothing is live.
  final String? livePrimaryServerId;
  final String? videoCodec;

  @override
  State<PullLinksPanel> createState() => _PullLinksPanelState();
}

class _PullLinksPanelState extends State<PullLinksPanel> {
  final _label = TextEditingController();
  final _max = TextEditingController();
  List<PullKey> _keys = const [];
  String _protocol = 'rtmp';

  @override
  void initState() {
    super.initState();
    if (widget.canManage) unawaited(_load());
  }

  @override
  void dispose() {
    _label.dispose();
    _max.dispose();
    super.dispose();
  }

  DataPlane? _server(String? id) => widget.servers.where((s) => s.id == id).firstOrNull;

  Future<void> _load() async {
    try {
      final keys = await context.api.listPullKeys(widget.projectId);
      if (mounted) setState(() => _keys = keys);
    } catch (_) {
      // Viewer role or no keys.
    }
  }

  Future<void> _create(String protocol) async {
    final notify = context.notify;
    try {
      await context.api.createPullKey(widget.projectId, _label.text.trim(), protocol, int.tryParse(_max.text));
      if (!mounted) return;
      _label.clear();
      _max.clear();
      setState(() => _protocol = 'rtmp');
      await _load();
    } catch (_) {
      notify.error(t('Something went wrong'));
    }
  }

  Future<void> _revoke(PullKey key) async {
    final notify = context.notify;
    try {
      await context.api.deletePullKey(widget.projectId, key.id);
      if (mounted) setState(() => _keys = [..._keys]..remove(key));
    } catch (_) {
      notify.error(t('Something went wrong'));
    }
  }

  String get _noTls => t('RTMPS is unavailable on this server (no TLS configured).');

  @override
  Widget build(BuildContext context) {
    final rtmps = _server(widget.selectedServer)?.publicRtmpsUrl.isNotEmpty ?? false;
    // Never leave the form on RTMPS when the selected server has no TLS.
    final protocol = _protocol == 'rtmps' && !rtmps ? 'rtmp' : _protocol;
    return Gap(
      children: [
        Muted(
          t(
            'Create a pull link to let other software pull this stream. Each link uses its own key — sharing it never exposes your stream key.',
          ),
        ),
        if (widget.canManage) ...[
          Segments(
            expand: true,
            options: [('rtmp', 'RTMP'), if (rtmps) ('rtmps', 'RTMPS'), ('srt', 'SRT')],
            value: protocol,
            onChanged: (v) => setState(() => _protocol = v),
          ),
          if (!rtmps) Muted(_noTls, size: 12),
          Field(controller: _label, hint: t('Label (e.g. OBS studio)')),
          Field(controller: _max, hint: t('Max viewers (optional)'), keyboard: TextInputType.number),
          ListenableBuilder(
            listenable: _label,
            builder: (_, _) => BusyButton(
              label: t('Create pull link'),
              onPressed: _label.text.trim().isEmpty ? null : () => _create(protocol),
            ),
          ),
        ],
        if (_keys.isEmpty) Muted(t('No pull links yet — create one to let other software pull this stream.')),
        for (final k in _keys) _key(k),
      ],
    );
  }

  Widget _key(PullKey k) {
    final live = _server(widget.livePrimaryServerId);
    final noTls = k.protocol == 'rtmps' && (live?.publicRtmpsUrl.isEmpty ?? true);
    final blocked = k.protocol.startsWith('rtmp') && rtmpVideoBlocked(widget.videoCodec);
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Gap(
        gap: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Strong(k.label),
                    Tag(k.protocol.toUpperCase(), color: context.c.accent),
                    if (k.maxConcurrentViewers != null)
                      Muted(t('max {0} viewers', {'0': k.maxConcurrentViewers}), size: 12),
                  ],
                ),
              ),
              if (widget.canManage)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: context.c.danger),
                  onPressed: () => _revoke(k),
                  child: Text(t('Revoke')),
                ),
            ],
          ),
          if (live == null)
            Muted(t('Waiting for ingress…'))
          else ...[
            CopyField(
              label: k.protocol.toUpperCase(),
              value: pullLink(live, k.protocol, k.key),
              disabled: noTls || blocked,
            ),
            if (noTls)
              Muted(_noTls, size: 12)
            else if (blocked)
              Muted(
                t('This link carries no video while the stream is {codecLabel} - use SRT.', {
                  'codecLabel': widget.videoCodec!.toUpperCase(),
                }),
                size: 12,
              ),
          ],
        ],
      ),
    );
  }
}
