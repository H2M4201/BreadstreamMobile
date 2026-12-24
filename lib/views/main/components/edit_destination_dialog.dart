import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/destination.dart';
import '../../../types/media.dart';
import '../../destinations/destination_form.dart';
import '../../destinations/service_form.dart';
import '../../destinations/services/services.dart';

/// "project @ server" for a link destination.
String linkLabel(ProjectDestination dest, List<LinkTarget> targets) {
  final project = targets.where((p) => p.projectId == dest.targetProjectId).firstOrNull;
  final server = project?.dataplanes.where((dp) => dp.id == dest.targetDataplaneId).firstOrNull;
  return '${project?.name ?? dest.targetProjectId ?? ''} @ ${server?.name ?? dest.targetDataplaneId ?? ''}';
}

class EditDestinationDialog extends StatefulWidget {
  const EditDestinationDialog({
    super.key,
    required this.destination,
    required this.onSave,
    required this.onDelete,
    required this.linkTargets,
  });

  final ProjectDestination destination;
  final Future<void> Function(CreateDestinationRequest) onSave;
  final void Function(String id) onDelete;
  final List<LinkTarget> linkTargets;

  @override
  State<EditDestinationDialog> createState() => _EditDestinationDialogState();
}

class _EditDestinationDialogState extends State<EditDestinationDialog> {
  late final ProjectDestination _dest = widget.destination;
  late String _name = _dest.name;
  late final _s = ServiceSettings(url: _dest.url, streamKey: _dest.streamKey)
    ..srtStreamId = _dest.srtStreamId
    ..srtLatencyMs = '${_dest.srtLatencyMs ?? 200}'
    ..hlsSegmentSeconds = _orDefault(_dest.hlsSegmentSeconds, 2)
    ..hlsPlaylistSize = _orDefault(_dest.hlsPlaylistSize, 6)
    ..hlsSegmentName = _dest.hlsSegmentName ?? ''
    ..hlsPlaylistName = _dest.hlsPlaylistName ?? '';
  String? _error;

  static String _orDefault(int? v, int d) => '${v == null || v == 0 ? d : v}';

  bool get _isSrt => _dest.protocol == 'srt';
  bool get _isHls => _dest.protocol == 'hls';
  bool get _isLink => _dest.protocol == 'project';

  Future<void> _save() async {
    // HLS uploads are HTTPS only, same rule as the create form.
    if (_isHls && !_s.url.startsWith('https://')) {
      return setState(() => _error = t('Upload URL must start with https://'));
    }
    final hls = _isHls ? _s.hls : null;
    // A link has no outbound credentials: only its label can change.
    final req = CreateDestinationRequest(
      name: _name,
      serviceId: _isLink ? 'project' : _dest.serviceId,
      url: _isLink ? '' : _s.url,
      streamKey: _isLink || _isSrt ? '' : _s.streamKey,
      protocol: _dest.protocol,
      isCustom: !_isLink && _dest.isCustom,
      srtStreamId: _isSrt ? _s.srtStreamId : null,
      srtPassphrase: _isSrt && _s.srtPassphrase.isNotEmpty ? _s.srtPassphrase : null,
      srtLatencyMs: _isSrt ? int.tryParse(_s.srtLatencyMs) : null,
      hlsSegmentSeconds: hls?.hlsSegmentSeconds,
      hlsPlaylistSize: hls?.hlsPlaylistSize,
      hlsSegmentName: hls?.hlsSegmentName,
      hlsPlaylistName: hls?.hlsPlaylistName,
      targetProjectId: _dest.targetProjectId,
      targetDataplaneId: _dest.targetDataplaneId,
    );
    // Close only on success: a revoked link or a rejected edit must stay visible.
    setState(() => _error = null);
    try {
      await widget.onSave(req);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = destinationSaveErrorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    // SRT is always editable; other protocols lock the URL for non-custom services.
    final urlLocked = !_isSrt && !_dest.isCustom;
    void edit(VoidCallback set) => setState(set);
    return AppDialog(
      title: t('Edit Destination'),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: c.danger),
          onPressed: () {
            Navigator.pop(context);
            widget.onDelete(_dest.id);
          },
          child: Text(t('Delete')),
        ),
        const CancelButton(),
        BusyButton(label: t('Save'), onPressed: _name.isEmpty || (!_isLink && _s.url.isEmpty) ? null : _save),
      ],
      child: Gap(
        children: [
          Field(label: t('Name'), initial: _name, onChanged: (v) => edit(() => _name = v)),
          if (_isLink)
            Muted('→ ${linkLabel(_dest, widget.linkTargets)}')
          else if (_isHls)
            // An unknown service id uses the custom upload form.
            ServiceForm(
              def: serviceById(_dest.serviceId) ?? serviceById('hls-custom')!,
              settings: _s,
              onChanged: () => setState(() {}),
            )
          else ...[
            Field(
              label: _isSrt ? t('SRT URL') : t('RTMP/SRT URL'),
              hint: _isSrt ? 'srt://example.com:6000' : 'rtmp://...',
              initial: _s.url,
              enabled: !urlLocked,
              helper: urlLocked ? t('URL is fixed for this service and cannot be edited') : null,
              onChanged: (v) => edit(() => _s.url = v),
            ),
            if (_isSrt) ...[
              Field(
                label: t('Stream ID (optional)'),
                initial: _s.srtStreamId,
                onChanged: (v) => _s.srtStreamId = v,
              ),
              Field(
                label: t('Passphrase (leave blank to keep unchanged)'),
                secret: true,
                showLabel: t('Show passphrase'),
                hideLabel: t('Hide passphrase'),
                onChanged: (v) => _s.srtPassphrase = v,
              ),
              Field(
                label: t('Latency (ms)'),
                number: true,
                initial: _s.srtLatencyMs,
                helper: t('SRT buffer for recovering lost packets. Default 200ms; raise for lossy/remote networks.'),
                onChanged: (v) => _s.srtLatencyMs = v,
              ),
            ] else
              Field(
                label: t('Stream Key'),
                secret: true,
                initial: _s.streamKey,
                showLabel: t('Show stream key'),
                hideLabel: t('Hide stream key'),
                onChanged: (v) => _s.streamKey = v,
              ),
          ],
          if (_error != null) InlineAlert(_error!, color: c.danger),
        ],
      ),
    );
  }
}
