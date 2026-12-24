import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../components/stat_card.dart';
import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/media.dart';
import '../../utils/api.dart';
import '../../utils/format.dart';
import '../../utils/format_bytes.dart';
import '../../utils/pick_video.dart';

String _size(num bytes) => formatBytes(bytes, [t('B'), t('KB'), t('MB'), t('GB'), t('TB')]);

/// "1h 5m" above an hour, "m:ss" below.
String formatMediaDuration(num? seconds) {
  if (seconds == null || seconds <= 0) return '—';
  final s = seconds.floor();
  final h = s ~/ 3600, m = s % 3600 ~/ 60;
  return h > 0 ? '${h}h ${m}m' : '$m:${'${s % 60}'.padLeft(2, '0')}';
}

/// Capacities only. Plan caps are round by construction, so whole GB keep them
/// reading as "100 GB". Never use this for a measured quantity: rounding
/// collapses anything under 500 MB to "0 GB".
String formatCapacity(num bytes) {
  if (bytes < 0) return t('Unlimited');
  if (bytes >= 1e12) return '${(bytes / 1e12).toStringAsFixed(bytes % 1e12 == 0 ? 0 : 1)} ${t('TB')}';
  return '${(bytes / 1e9).round()} ${t('GB')}';
}

enum _Sort { date, size, expires }

class StorageView extends StatefulWidget {
  const StorageView({super.key});

  @override
  State<StorageView> createState() => _StorageViewState();
}

class _StorageViewState extends State<StorageView> {
  bool _showRecordings = false;
  List<Recording> _recordings = const [];
  List<VodAsset> _vods = const [];
  PlanInfo? _plan;
  int _used = 0;
  bool _loading = true, _error = false;
  _Sort _sort = _Sort.date;
  bool _descending = true;
  int? _uploadPct;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final api = context.api;
    var failed = false;
    try {
      final (plan, recs, vods) = await (api.getPlanInfo(), api.getRecordings(), api.getVods()).wait;
      _plan = plan;
      _recordings = recs.recordings;
      _used = recs.storageUsedBytes;
      _vods = vods;
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _error = failed;
      });
    }
  }

  void _retry() {
    setState(() => _loading = true);
    unawaited(_load());
  }

  Future<void> _upload() async {
    final file = await pickVideo();
    if (file == null || !mounted) return;
    final api = context.api;
    final notify = context.notify;
    setState(() => _uploadPct = 0);
    try {
      await api.uploadVodAsset(null, file, 'library', (pct) {
        if (mounted && pct != _uploadPct) setState(() => _uploadPct = pct);
      });
      notify.success(t('"{0}" uploaded', {'0': file.name}));
    } catch (_) {
      notify.error(t('Failed to upload "{0}"', {'0': file.name}));
    }
    if (!mounted) return;
    setState(() => _uploadPct = null);
    try {
      final vods = await api.getVods();
      if (mounted) setState(() => _vods = vods);
    } catch (_) {
      // Pull to refresh picks it up.
    }
  }

  Future<void> _deleteVod(VodAsset v) async {
    final ok = await confirm(
      context,
      title: t('Delete "{0}"?', {'0': v.name}),
      body: t('This cannot be undone.'),
      tone: ConfirmTone.danger,
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    final before = _vods;
    setState(() => _vods = [...before]..remove(v));
    try {
      await context.api.deleteVod(v.id);
      notify.success(t('Video deleted'));
    } catch (e) {
      if (mounted) setState(() => _vods = before);
      notify.error(
        e is ApiException && e.status == 409
            ? t('"{0}" is used by a scheduled or running playout and can\'t be deleted.', {'0': v.name})
            : t('Failed to delete video'),
      );
    }
  }

  Future<void> _deleteRecording(Recording r) async {
    final ok = await confirm(
      context,
      title: t('Delete this recording?'),
      body: t('This permanently removes the video file from storage. This cannot be undone.'),
      tone: ConfirmTone.danger,
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    final (before, usedBefore) = (_recordings, _used);
    setState(() {
      _recordings = [...before]..remove(r);
      // Only completed recordings count toward stored bytes.
      if (r.status == 'complete') _used = max(0, _used - r.sizeBytes);
    });
    try {
      await context.api.deleteRecording(r.id);
      notify.success(t('Recording deleted'));
    } catch (e) {
      final inProgress = e is ApiException && e.status == 409;
      notify.error(
        inProgress
            ? t("This recording is still in progress and can't be deleted yet.")
            : t('Failed to delete recording'),
      );
      if (!mounted) return;
      setState(() {
        _recordings = before;
        _used = usedBefore;
      });
      // The row's status is stale, so fetch it again.
      if (inProgress) await _load();
    }
  }

  Future<void> _download(Recording r) async {
    final notify = context.notify;
    try {
      await context.api.downloadRecording(r.id);
    } catch (_) {
      notify.error(t('Something went wrong'));
    }
  }

  List<Recording> get _sorted {
    // Recordings that never expire sort after every date.
    num key(Recording r) => switch (_sort) {
      _Sort.date => parseDate(r.startedAt)?.millisecondsSinceEpoch ?? 0,
      _Sort.size => r.sizeBytes,
      _Sort.expires => parseDate(r.discardAt)?.millisecondsSinceEpoch ?? double.infinity,
    };
    final sign = _descending ? -1 : 1;
    return [..._recordings]..sort((a, b) => key(a).compareTo(key(b)) * sign);
  }

  @override
  Widget build(BuildContext context) => PageBody(
    title: t('Storage'),
    trailing: Muted('${_size(_used)} ${t('used')}'),
    onRefresh: _load,
    children: [
      Segments(
        expand: true,
        options: [(false, t('VODs')), (true, t('Recordings'))],
        value: _showRecordings,
        onChanged: (v) => setState(() => _showRecordings = v),
      ),
      const SizedBox(height: 14),
      if (_showRecordings) _recordingsTab() else _vodsTab(),
    ],
  );

  Widget _vodsTab() => Gap(
    gap: 14,
    children: [
      InlineAlert(t('VOD files are loop sources you can use across projects.'), color: context.c.accent),
      BusyButton(
        label: _uploadPct == null ? t('Upload video') : t('Uploading… {uploadPct}%', {'uploadPct': _uploadPct}),
        icon: Icons.upload,
        onPressed: _upload,
      ),
      if (_uploadPct != null) LinearProgressIndicator(value: _uploadPct! / 100),
      PageState(
        loading: _loading,
        error: _error,
        onRetry: _retry,
        isEmpty: _vods.isEmpty,
        empty: EmptyState(
          title: t('No videos yet'),
          body: t('Upload a video to use it for scheduled or instant playout.'),
        ),
        builder: (context) => Gap(
          gap: 10,
          children: [
            for (final v in _vods)
              _row(
                title: v.name,
                subtitle: '${_size(v.sizeBytes)} · ${formatMediaDuration(v.durationMs / 1000)}',
                badge: (
                  v.status,
                  switch (v.status) {
                    'ready' => context.c.success,
                    'error' => context.c.danger,
                    _ => context.c.textMuted,
                  },
                ),
                actions: [_iconButton(t('Delete video'), Icons.delete_outline, () => _deleteVod(v))],
              ),
          ],
        ),
      ),
    ],
  );

  Widget _recordingsTab() => Gap(
    gap: 14,
    children: [
      CardGrid(
        children: [
          StatCard(label: t('Total Recordings'), value: '${_recordings.length}'),
          StatCard(
            label: t('Storage Used'),
            value: _size(_used),
            sub: '/ ${_plan == null ? '—' : formatCapacity(_plan!.maxStorageBytes)}',
          ),
          StatCard(
            label: t('Retention'),
            value: _plan == null ? '—' : t('{0} days', {'0': _plan!.retentionDays}),
            sub: t('Auto-deleted after expiry'),
          ),
        ],
      ),
      PageState(
        loading: _loading,
        error: _error,
        onRetry: _retry,
        isEmpty: _recordings.isEmpty,
        empty: EmptyState(
          title: t('No recordings yet'),
          body: t('Enable recording on a live stream to save it here.'),
        ),
        builder: (_) => Gap(
          gap: 10,
          children: [
            Wrap(
              spacing: 8,
              children: [
                for (final (sort, label) in [
                  (_Sort.date, t('Date')),
                  (_Sort.size, t('Size')),
                  (_Sort.expires, t('Expires')),
                ])
                  ChoiceChip(
                    label: Text('$label${sort == _sort ? (_descending ? ' ▼' : ' ▲') : ''}'),
                    selected: sort == _sort,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _descending = sort != _sort || !_descending;
                      _sort = sort;
                    }),
                  ),
              ],
            ),
            for (final r in _sorted) _recording(r),
          ],
        ),
      ),
    ],
  );

  Widget _recording(Recording r) {
    final c = context.c;
    final until = parseDate(r.discardAt)?.difference(DateTime.now()).inHours;
    final hours = until == null ? null : max(0, until);
    // The data plane is still writing these, so the API refuses to delete them.
    final busy = r.status == 'recording' || r.status == 'stopping';
    return _row(
      title: formatDate(r.startedAt),
      subtitle: '${r.projectName ?? '—'} · ${_size(r.sizeBytes)} · ${formatMediaDuration(r.durationSeconds)}',
      note: hours == null
          ? (t('N/A'), c.textMuted)
          : (
              hours < 24 ? t('{h}h left', {'h': hours}) : t('{0}d left', {'0': hours ~/ 24}),
              hours <= 48
                  ? c.danger
                  : hours <= 96
                  ? c.warning
                  : c.success,
            ),
      badge: switch (r.status) {
        'complete' => (t('complete'), c.success),
        'recording' => (t('recording'), c.accent),
        'stopping' => (t('stopping'), c.textMuted),
        'finalizing' => (t('finalizing'), c.accent),
        'interrupted' => (t('interrupted'), c.warning),
        'error' => (t('error'), c.danger),
        'missing' => (t('Missing'), c.danger),
        final s => (s, c.textMuted),
      },
      actions: [
        if (r.status == 'complete') _iconButton(t('Download recording'), Icons.download, () => _download(r)),
        _iconButton(
          busy ? t("Can't delete while the recording is still in progress") : t('Delete recording'),
          Icons.delete_outline,
          busy ? null : () => _deleteRecording(r),
        ),
      ],
    );
  }

  Widget _iconButton(String label, IconData icon, VoidCallback? onPressed) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: 20, color: onPressed == null ? context.c.textFaint : context.c.textMuted),
  );

  Widget _row({
    required String title,
    required String subtitle,
    required (String, Color) badge,
    required List<Widget> actions,
    (String, Color)? note,
  }) => Panel(
    padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Strong(title, size: 13, maxLines: 1),
              Muted(subtitle, size: 12),
              if (note != null) Muted(note.$1, size: 12, color: note.$2),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Tag(badge.$1, color: badge.$2),
        ...actions,
      ],
    ),
  );
}
