import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../components/stat_card.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/session.dart';
import '../../utils/format.dart';
import 'bandwidth_chart.dart';
import 'usage_buckets.dart';

String _gb(num bytes, [int digits = 2]) => '${(bytes / 1e9).toStringAsFixed(digits)} GB';

String _duration(int seconds) {
  if (seconds < 60) return '${seconds}s';
  if (seconds < 3600) return '${seconds ~/ 60}m';
  final m = seconds % 3600 ~/ 60;
  return m > 0 ? '${seconds ~/ 3600}h ${m}m' : '${seconds ~/ 3600}h';
}

String _clock(String iso) {
  final d = parseDate(iso);
  return d == null ? '—' : DateFormat.Hms(i18n.locale).format(d);
}

String _bitrate(double kbps) => kbps > 0 ? '${formatInt(kbps.round())} Kbps' : '—';

class AnalyticsView extends StatefulWidget {
  const AnalyticsView({super.key});

  @override
  State<AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends State<AnalyticsView> {
  int _days = 7;
  bool _cumulative = false;
  List<StreamSession> _sessions = const [];
  int _total = 0;
  bool _loading = true, _error = false;
  BillingInfo? _billing;
  String? _expanded;
  final _details = <String, SessionDetail>{};

  @override
  void initState() {
    super.initState();
    unawaited(_loadSessions());
    unawaited(_loadBilling());
  }

  Future<void> _loadSessions() async {
    final days = _days;
    var failed = false;
    ({List<StreamSession> sessions, int total})? page;
    try {
      page = await context.api.getSessionHistory(days: days, limit: 200);
    } catch (_) {
      failed = true;
    }
    // A newer range was picked while this one loaded.
    if (!mounted || days != _days) return;
    setState(() {
      _loading = false;
      _error = failed;
      if (page != null) {
        _sessions = page.sessions;
        _total = page.total;
      }
    });
  }

  Future<void> _loadBilling() async {
    try {
      final b = await context.api.getBillingInfo();
      if (mounted) setState(() => _billing = b);
    } catch (e) {
      debugPrint('billing: $e');
    }
  }

  void _setDays(int days) {
    if (days == _days) return;
    setState(() {
      _days = days;
      _loading = true;
    });
    unawaited(_loadSessions());
  }

  void _setMode(bool cumulative) {
    setState(() => _cumulative = cumulative);
    if (cumulative) _setDays(30);
  }

  Future<void> _toggle(String id) async {
    setState(() => _expanded = _expanded == id ? null : id);
    if (_details.containsKey(id)) return;
    final notify = context.notify;
    try {
      final d = await context.api.getSessionDetail(id);
      if (mounted) setState(() => _details[id] = d);
    } catch (_) {
      notify.error(t('Failed to load session detail'));
      // Collapsed again, so the next tap retries.
      if (mounted && _expanded == id) setState(() => _expanded = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fraction = _billing?.quota.fractionUsed;
    return PageBody(
      title: t('Analytics'),
      onRefresh: () => Future.wait([_loadSessions(), _loadBilling()]),
      children: [
        Gap(
          gap: 14,
          children: [
            Segments(
              expand: true,
              options: [(false, t('Per period')), (true, t('Cumulative'))],
              value: _cumulative,
              onChanged: _setMode,
            ),
            if (!_cumulative)
              Segments(
                expand: true,
                options: [(1, t('1d')), (7, t('7d')), (30, t('30d'))],
                value: _days,
                onChanged: _setDays,
              ),
            CardGrid(
              children: [
                StatCard(
                  label: t('Total Ingress'),
                  value: _gb(_sessions.fold(0, (n, s) => n + s.ingressBytes), 1),
                  color: c.accent,
                ),
                StatCard(
                  label: t('Total Egress'),
                  value: _gb(_sessions.fold(0, (n, s) => n + s.egressBytes), 1),
                  color: c.success,
                ),
                StatCard(label: t('Stream Sessions'), value: '$_total'),
                StatCard(
                  label: t('Monthly Bandwidth'),
                  value: fraction != null && fraction.isFinite ? '${(fraction * 100).round()}%' : '—',
                ),
              ],
            ),
            PageState(
              loading: _loading,
              error: _error,
              onRetry: () {
                setState(() => _loading = true);
                unawaited(_loadSessions());
              },
              isEmpty: _sessions.isEmpty,
              empty: EmptyState(
                title: t('No sessions yet'),
                body: t('Stream sessions from the selected period will appear here.'),
              ),
              builder: (_) => Gap(
                gap: 14,
                children: [
                  Panel(
                    child: Gap(
                      children: [
                        Strong(t('Bandwidth Usage')),
                        BandwidthChart(
                          buckets: buildUsageBuckets(_sessions, _days),
                          cumulative: _cumulative,
                          quotaGB: (_billing?.quota.planBytes ?? 0) / 1e9,
                        ),
                      ],
                    ),
                  ),
                  Strong(t('Session History')),
                  for (final s in _sessions) _session(s),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _session(StreamSession s) {
    final c = context.c;
    final open = _expanded == s.id;
    return Panel(
      onTap: () => _toggle(s.id),
      child: Gap(
        gap: 6,
        children: [
          Row(
            children: [
              Expanded(child: Strong(s.projectName?.isNotEmpty ?? false ? s.projectName! : t('No project'))),
              Icon(open ? Icons.expand_less : Icons.expand_more, color: c.textMuted),
            ],
          ),
          if (s.sourceProjectName?.isNotEmpty ?? false)
            Muted(t('Linked from {0}', {'0': s.sourceProjectName}), size: 12),
          Muted('${formatDateTime(s.startedAt)} → ${formatDateTime(s.endedAt)}', size: 12),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              for (final (label, value) in [
                (t('Duration'), _duration(s.durationSeconds)),
                (t('Avg Bitrate'), '${formatInt(s.avgBitrateKbps.round())} Kbps'),
                (t('Ingress'), _gb(s.ingressBytes)),
                (t('Egress'), _gb(s.egressBytes)),
              ])
                Text.rich(
                  TextSpan(
                    text: '$label ',
                    style: TextStyle(fontSize: 12, color: c.textMuted),
                    children: [
                      TextSpan(
                        text: value,
                        style: TextStyle(color: c.text, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (open) ...[
            Divider(height: 12, color: c.surfaceBorder),
            if (_details[s.id] case final d?) _SessionDetailRows(d) else Muted(t('Loading…'), size: 12),
          ],
        ],
      ),
    );
  }
}

class _SessionDetailRows extends StatelessWidget {
  const _SessionDetailRows(this.detail);

  final SessionDetail detail;

  @override
  Widget build(BuildContext context) {
    final destinations = detail.destinations.where((g) => g.totalEgressBytes > 0).toList();
    final recording = detail.recording;
    if (destinations.isEmpty && detail.viewers.isEmpty && recording == null) {
      return Muted(t('No destinations, viewers, or recording.'), size: 12);
    }
    Widget row(String left, String right, {bool strong = false}) => Row(
      spacing: 8,
      children: [
        Expanded(child: strong ? Strong(left, size: 12) : Muted(left, size: 11)),
        Muted(right, size: strong ? 12 : 11),
      ],
    );
    String span(String from, String to, int seconds, double kbps) =>
        '${_clock(from)}–${_clock(to)} · ${_duration(seconds)} · ${_bitrate(kbps)}';
    return Gap(
      gap: 6,
      children: [
        if (destinations.isNotEmpty) SectionLabel(t('Destinations')),
        for (final g in destinations) ...[
          row('${g.name} · ${g.protocol}', _gb(g.totalEgressBytes), strong: true),
          for (final iv in g.intervals)
            row(span(iv.startedAt, iv.endedAt, iv.durationSeconds, iv.avgBitrateKbps), _gb(iv.egressBytes)),
        ],
        if (detail.viewers.isNotEmpty) SectionLabel(t('Viewers')),
        for (final v in detail.viewers) ...[
          row('${v.label.isEmpty ? t('Unknown') : v.label} · ${v.protocol}', _gb(v.egressBytes), strong: true),
          Muted(span(v.startedAt, v.endedAt, v.durationSeconds, v.avgBitrateKbps), size: 11),
        ],
        if (recording != null) ...[SectionLabel(t('Recording')), row(recording.status, _gb(recording.sizeBytes))],
      ],
    );
  }
}
