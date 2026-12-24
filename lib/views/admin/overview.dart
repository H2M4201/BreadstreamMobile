import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/stat_card.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/admin.dart';
import '../../utils/format.dart';

class AdminOverview extends StatefulWidget {
  const AdminOverview({super.key});

  @override
  State<AdminOverview> createState() => _AdminOverviewState();
}

class _AdminOverviewState extends State<AdminOverview> {
  List<AdminUser> _users = const [];
  List<AdminDataPlane> _dataplanes = const [];
  List<AdminVod> _vods = const [];
  List<AuditEntry> _audit = const [];
  bool _loading = true, _error = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final api = context.api;
    var failed = false;
    try {
      final (users, dataplanes, vods, audit) = await (
        api.adminListUsers(limit: 200),
        api.adminListDataplanes(),
        api.adminListVods(limit: 200),
        api.adminListAuditLog(limit: 30),
      ).wait;
      _users = users.users;
      _dataplanes = dataplanes;
      _vods = vods.vods;
      _audit = audit;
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

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PageState(
      loading: _loading,
      error: _error,
      onRetry: () {
        setState(() => _loading = true);
        unawaited(_load());
      },
      builder: (_) {
        final online = _dataplanes.where((d) => d.isOnline).length;
        final offline = _dataplanes.where((d) => d.isEnabled && !d.isOnline).length;
        final ready = _vods.where((v) => v.status == 'ready').length;
        return Gap(
          gap: 14,
          children: [
            CardGrid(
              children: [
                StatCard(
                  label: t('Total Users'),
                  value: '${_users.length}',
                  sub: t('{n} active', {'n': _users.where((u) => u.isActive).length}),
                  color: c.info,
                ),
                StatCard(
                  label: t('Active Streams'),
                  value: '${_dataplanes.fold(0, (n, d) => n + d.currentStreams)}',
                  color: c.accent,
                ),
                StatCard(
                  label: t('Dataplanes Online'),
                  value: '$online/${_dataplanes.length}',
                  sub: offline > 0 ? t('{n} offline', {'n': offline}) : null,
                  color: online == _dataplanes.length ? c.success : c.warning,
                ),
                StatCard(
                  label: t('VODs Ready'),
                  value: '$ready',
                  sub: t('{n} processing', {'n': _vods.length - ready}),
                  color: c.success,
                ),
              ],
            ),
            Panel(
              child: Gap(
                children: [
                  Strong(t('Recent Activity')),
                  if (_audit.isEmpty) Muted(t('No recent activity')),
                  for (final e in _audit)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(child: Text(e.action, style: const TextStyle(fontSize: 13))),
                            Muted(formatDateTime(e.createdAt), size: 11, color: c.textDim),
                          ],
                        ),
                        Muted(
                          '${e.actorEmail.isEmpty ? e.actorSubject : e.actorEmail} → ${e.targetType}:${e.targetId}',
                          size: 11,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
