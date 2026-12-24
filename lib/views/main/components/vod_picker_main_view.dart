import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../components/vod_preview_dialog.dart';
import '../../../contexts/scope.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/media.dart';
import '../../../utils/format.dart';
import '../../../utils/format_bytes.dart';
import '../../../utils/pick_video.dart';

class VodPickerMainView extends StatefulWidget {
  const VodPickerMainView({super.key, required this.projectId, required this.selectedVod, required this.onSelect});

  final String projectId;
  final VodAsset? selectedVod;
  final ValueChanged<VodAsset?> onSelect;

  @override
  State<VodPickerMainView> createState() => _VodPickerMainViewState();
}

class _VodPickerMainViewState extends State<VodPickerMainView> {
  List<VodAsset> _vods = const [];
  bool _loading = true;
  int? _uploadPct;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final notify = context.notify;
    try {
      // Library VODs are user-scoped loop sources usable across projects, so
      // list by purpose rather than project (Storage uploads have no project).
      _vods = await context.api.getVods(purpose: 'library');
    } catch (_) {
      notify.error(t('Failed to load VOD files'));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _upload() async {
    final file = await pickVideo();
    if (file == null || !mounted) return;
    final notify = context.notify;
    setState(() => _uploadPct = 0);
    try {
      await context.api.uploadVodAsset(widget.projectId, file, 'library', (pct) {
        if (mounted && pct != _uploadPct) setState(() => _uploadPct = pct);
      });
      notify.success(t('File uploaded successfully'));
      if (mounted) await _load();
    } catch (_) {
      notify.error(t('Failed to upload file'));
    }
    if (mounted) setState(() => _uploadPct = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (_loading) return const CenteredSpinner(padding: 60);
    return Gap(
      gap: 10,
      children: [
        Strong(t('Select a VOD file'), size: 19),
        Muted(t('Choose a file from your storage to stream as a live source.')),
        if (_vods.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Muted(t('No VOD files available. Upload one below.'), italic: true, align: TextAlign.center),
          ),
        for (final v in _vods) _row(c, v, selected: widget.selectedVod?.id == v.id),
        BusyButton(
          label: _uploadPct == null ? t('Upload a new file to Storage') : '${t('Uploading...')} $_uploadPct%',
          icon: Icons.add,
          variant: BusyVariant.text,
          onPressed: _upload,
        ),
      ],
    );
  }

  Widget _row(Palette c, VodAsset v, {required bool selected}) => Semantics(
    selected: selected,
    child: Panel(
      radius: 10,
      padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
      color: selected ? c.accentDim : null,
      borderColor: selected ? c.accent : null,
      onTap: () => widget.onSelect(selected ? null : v),
      child: Row(
        children: [
          Icon(Icons.movie_outlined, color: c.textMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Strong(v.name, maxLines: 1),
                Muted(
                  '${v.sizeBytes > 0 ? formatBytes(v.sizeBytes) : 'N/A'} / ${formatDate(v.createdAt, fallback: 'N/A')}',
                  size: 12,
                ),
              ],
            ),
          ),
          if (v.status == 'ready')
            IconButton(
              tooltip: t('Preview'),
              onPressed: () => showVodPreview(context, v.name, () => context.api.getVodPreview(v.id)),
              icon: Icon(Icons.play_arrow, size: 20, color: c.textMuted),
            )
          else
            const SizedBox(height: 40),
          Icon(
            selected ? Icons.check_circle : Icons.circle_outlined,
            size: 20,
            color: selected ? c.accent : c.surfaceBorder,
          ),
        ],
      ),
    ),
  );
}
