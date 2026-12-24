import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/auth.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/format.dart';
import '../../utils/format_bytes.dart';
import 'admin_common.dart';

const _pageSize = 25;

String _duration(int ms) {
  final s = ms ~/ 1000, m = s ~/ 60, h = m ~/ 60;
  if (h > 0) return '${h}h ${m % 60}m';
  return m > 0 ? '${m}m ${s % 60}s' : '${s}s';
}

/// The data plane is still writing these, so the server refuses to delete them
/// unless they are stale.
bool recordingDeleteBlocked(AdminRecording r) =>
    const ['recording', 'stopping', 'finalizing'].contains(r.status) && !r.isStale;

class AdminStorage extends StatefulWidget {
  const AdminStorage({super.key});

  @override
  State<AdminStorage> createState() => _AdminStorageState();
}

class _AdminStorageState extends State<AdminStorage> {
  bool _showVods = false;
  List<AdminRecording> _recordings = const [];
  List<AdminVod> _vods = const [];
  int _total = 0, _page = 0;
  bool _loading = true, _error = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final request = ++_request;
    final api = context.api;
    final offset = _page * _pageSize;
    var failed = false;
    try {
      if (_showVods) {
        final p = await api.adminListVods(limit: _pageSize, offset: offset);
        if (request == _request) {
          _vods = p.vods;
          _total = p.total;
        }
      } else {
        final p = await api.adminListRecordings(limit: _pageSize, offset: offset);
        if (request == _request) {
          _recordings = p.recordings;
          _total = p.total;
        }
      }
    } catch (_) {
      failed = true;
    }
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _error = failed;
    });
  }

  void _show({bool? vods, int page = 0}) {
    setState(() {
      _showVods = vods ?? _showVods;
      _page = page;
      _loading = true;
    });
    unawaited(_load());
  }

  /// One dialog: it names what is being destroyed and whose it is, and the
  /// mandatory reason is what makes the action deliberate.
  Future<void> _delete({
    required String title,
    required int bytes,
    required String owner,
    required String placeholder,
    required Future<void> Function(String reason) action,
    required String done,
    required String failure,
  }) async {
    final notify = context.notify;
    final reason = await prompt(
      context,
      title: title,
      body: t(
        'This permanently removes {0} belonging to {owner} and cannot be undone. Give a reason for the audit log.',
        {'0': formatBytes(bytes), 'owner': owner},
      ),
      tone: ConfirmTone.danger,
      placeholder: placeholder,
      confirmLabel: t('Delete'),
    );
    if (reason == null) return;
    if (reason.trim().isEmpty) return notify.error(t("A reason is required to delete another user's content."));
    try {
      await action(reason.trim());
      notify.success(done);
      if (mounted) await _load();
    } catch (e) {
      notify.error(errorText(e, failure));
    }
  }

  void _deleteRecording(AdminRecording r) => unawaited(
    _delete(
      title: t('Delete this recording?'),
      bytes: r.sizeBytes,
      owner: r.ownerDisplayName ?? r.ownerEmail,
      placeholder: t('e.g. abuse report #1234'),
      action: (reason) => context.api.adminDeleteRecording(r.id, reason),
      done: t('Recording deleted.'),
      failure: t('Failed to delete recording'),
    ),
  );

  void _deleteVod(AdminVod v) => unawaited(
    _delete(
      title: t('Delete "{0}"?', {'0': v.name}),
      bytes: v.sizeBytes,
      owner: v.ownerDisplayName ?? v.ownerEmail,
      placeholder: t('e.g. copyright takedown #1234'),
      action: (reason) => context.api.adminDeleteVod(v.id, reason),
      done: t('VOD deleted.'),
      failure: t('Failed to delete VOD'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Moderators can see every user's storage but not remove any of it; the
    // server enforces the same split on the DELETE routes.
    final canDelete = context.auth.hasRole(PlatformRole.admin);
    final pages = (_total / _pageSize).ceil();
    return Gap(
      gap: 14,
      children: [
        AdminHeader(t('Storage')),
        Segments(
          expand: true,
          options: [(false, t('Records')), (true, t('VODs'))],
          value: _showVods,
          onChanged: (v) => _show(vods: v),
        ),
        PageState(
          loading: _loading,
          error: _error,
          onRetry: () => _show(page: _page),
          isEmpty: _showVods ? _vods.isEmpty : _recordings.isEmpty,
          empty: EmptyState(title: _showVods ? t('No VODs found') : t('No recordings found')),
          builder: (_) => Gap(
            gap: 10,
            children: [
              if (_showVods)
                for (final v in _vods)
                  _row(
                    title: v.name,
                    status: v.status,
                    owner: (v.ownerDisplayName, v.ownerEmail),
                    detail: '${_duration(v.durationMs)} · ${formatBytes(v.sizeBytes)} · ${formatDate(v.createdAt)}',
                    onDelete: () => _deleteVod(v),
                    canDelete: canDelete,
                  )
              else
                for (final r in _recordings)
                  _row(
                    title: shortId(r.id),
                    status: r.status,
                    stale: r.isStale,
                    owner: (r.ownerDisplayName, r.ownerEmail),
                    detail:
                        '${formatBytes(r.sizeBytes)} · ${formatDateTime(r.startedAt)}'
                        '${r.endedAt == null ? '' : ' → ${formatDateTime(r.endedAt!)}'}',
                    hint: recordingDeleteBlocked(r)
                        ? t('Still being recorded — wait for it to finish')
                        : r.isStale
                        ? t('Abandoned — nothing has written this recording for a while')
                        : null,
                    onDelete: recordingDeleteBlocked(r) ? null : () => _deleteRecording(r),
                    canDelete: canDelete,
                  ),
              if (pages > 1)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: t('Previous page'),
                      onPressed: _page == 0 ? null : () => _show(page: _page - 1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Muted('${_page + 1} / $pages'),
                    IconButton(
                      tooltip: t('Next page'),
                      onPressed: _page + 1 >= pages ? null : () => _show(page: _page + 1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _row({
    required String title,
    required String status,
    required (String?, String) owner,
    required String detail,
    required VoidCallback? onDelete,
    required bool canDelete,
    bool stale = false,
    String? hint,
  }) {
    final c = context.c;
    final (name, email) = owner;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      child: Row(
        children: [
          Expanded(
            child: Gap(
              gap: 4,
              children: [
                Row(
                  spacing: 6,
                  children: [
                    Flexible(child: Strong(title, maxLines: 1)),
                    Tag(
                      capitalized(status),
                      color: switch (status) {
                        'ready' || 'complete' => c.success,
                        'error' => c.danger,
                        'recording' || 'uploading' => c.info,
                        _ => null,
                      },
                    ),
                    if (stale) Tag(t('Stale'), color: c.warning),
                  ],
                ),
                Muted(
                  email.isEmpty && name == null ? t('Deleted user') : [?name, if (email.isNotEmpty) email].join(' · '),
                  size: 12,
                ),
                Muted(detail, size: 11),
                if (hint != null && canDelete) Muted(hint, size: 11, color: c.warning),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              tooltip: t('Delete'),
              onPressed: onDelete,
              icon: Icon(Icons.delete_outline, size: 20, color: onDelete == null ? c.textFaint : c.danger),
            ),
        ],
      ),
    );
  }
}
