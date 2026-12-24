import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../components/ui/widgets.dart';
import '../../../i18n.dart';
import '../../../theme/palette.dart';
import '../../../types/session.dart';
import '../../../utils/format.dart';
import '../../destinations/services/services.dart';
import '../hooks/elapsed.dart';
import 'channels_panel.dart' show shortCodec;

String _bitrate(double? kbps) {
  if (kbps == null || kbps == 0) return 'N/A';
  return kbps >= 10000 ? '${(kbps / 1000).toStringAsFixed(2)} Mbps' : '${kbps.round()} Kbps';
}

String _loss(double? pct) => pct == null
    ? 'N/A'
    : pct == 0
    ? '0%'
    : '${pct.toStringAsFixed(2)}%';
String _rtt(double? ms) => ms == null ? 'N/A' : '${ms.round()} ms';
String _dropped(int? n) => n == null || n == 0 ? '0' : formatInt(n);

class LiveAnalyticsView extends StatefulWidget {
  const LiveAnalyticsView({super.key, required this.session});

  final ActiveSession session;

  @override
  State<LiveAnalyticsView> createState() => _LiveAnalyticsViewState();
}

class _LiveAnalyticsViewState extends State<LiveAnalyticsView> {
  static const _maxSamples = 60;

  /// Egress bitrate per destination, one sample per snapshot.
  final _history = <String, List<double>>{};

  @override
  void initState() {
    super.initState();
    _sample();
  }

  @override
  void didUpdateWidget(LiveAnalyticsView old) {
    super.didUpdateWidget(old);
    if (!identical(old.session, widget.session)) _sample();
  }

  void _sample() {
    for (final d in widget.session.destinations) {
      final h = _history.putIfAbsent(d.id, () => []);
      h.add(d.egressKbps ?? 0);
      if (h.length > _maxSamples) h.removeAt(0);
    }
  }

  Color _warn(num? value, num threshold) {
    if (value == null || value == 0) return context.c.textDim;
    return value > threshold ? context.c.warning : context.c.text;
  }

  Widget _grid(List<(String, String, Color?)> stats) => LayoutBuilder(
    builder: (context, box) => Wrap(
      runSpacing: 10,
      children: [
        for (final (label, value, color) in stats)
          SizedBox(
            width: box.maxWidth / 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Muted(label.toUpperCase(), size: 10),
                Strong(value, size: 13, color: color, maxLines: 1),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _ingress(String title, IngressEndpoint? i, {bool backup = false}) {
    final c = context.c;
    final connected = i?.connected ?? false;
    return Opacity(
      opacity: backup && !connected ? 0.55 : 1,
      child: Panel(
        padding: const EdgeInsets.all(14),
        child: Gap(
          children: [
            SectionLabel(title),
            if (backup && !connected)
              Muted(t('No backup source connected'), size: 12, italic: true)
            else
              Elapsed(
                startedAt: connected ? i?.startedAt : null,
                builder: (_, uptime) => _grid([
                  (t('Protocol'), i == null || i.protocol.isEmpty ? 'N/A' : i.protocol.toUpperCase(), null),
                  (t('Edge node'), i == null || i.edgeNode.isEmpty ? 'N/A' : i.edgeNode, null),
                  (t('Bitrate'), _bitrate(i?.bitrateKbps), null),
                  (t('Uptime'), uptime, null),
                  // Only SRT measures these; RTMP (TCP) has none.
                  if (connected && i!.protocol == 'srt') ...[
                    (t('Packet loss'), _loss(i.packetLossPct), _warn(i.packetLossPct, 0.5)),
                    (t('RTT'), _rtt(i.rttMs), _warn(i.rttMs, 100)),
                    (t('Dropped'), _dropped(i.droppedFrames), _warn(i.droppedFrames, 0)),
                  ],
                  (
                    t('Health'),
                    connected ? t('Connected') : t('Disconnected'),
                    connected ? c.success : c.textDim,
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }

  List<(String, String, Color?)> _transport(
    double? egress,
    double? loss,
    double? rtt,
    int? dropped, {
    required bool measured,
    String? uptime,
  }) => [
    (
      t('Egress'),
      egress == null || egress == 0 ? 'N/A Kbps' : '${egress.round()} Kbps',
      egress == null || egress == 0 ? context.c.textDim : context.c.success,
    ),
    if (uptime != null) (t('Uptime'), uptime, null),
    (t('Packet loss'), measured ? _loss(loss) : 'N/A', _warn(loss, 0.5)),
    (t('RTT'), measured ? _rtt(rtt) : 'N/A', _warn(rtt, 100)),
    (t('Dropped'), _dropped(dropped), _warn(dropped, 0)),
  ];

  ({String label, Color color}) _health(SessionDestination d) {
    final c = context.c;
    // Gated by the data plane, so nothing is being pushed. Surface that instead
    // of a misleading "Healthy".
    if (d.status == 'unsupported_codec') {
      final short = shortCodec(widget.session.videoCodec);
      return (
        label: short.isEmpty ? t('Codec not supported') : t('{0} not supported', {'0': short}),
        color: c.warning,
      );
    }
    final degraded = (d.packetLossPct ?? 0) > 0.5 || (d.rttMs ?? 0) > 100 || (d.droppedFrames ?? 0) > 0;
    return degraded ? (label: t('Degraded'), color: c.warning) : (label: t('Healthy'), color: c.success);
  }

  Widget _destination(SessionDestination d) {
    final c = context.c;
    final health = _health(d);
    final history = _history[d.id] ?? const <double>[];
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Gap(
        children: [
          Row(
            spacing: 10,
            children: [
              ServiceIcon(d.serviceId ?? ''),
              Expanded(child: Strong(d.name.isEmpty ? t('Unknown') : d.name, maxLines: 1)),
              Tag((d.protocol ?? 'N/A').toUpperCase(), color: c.accent),
              Tag(health.label, color: health.color),
            ],
          ),
          _grid(
            _transport(
              d.egressKbps,
              d.packetLossPct,
              d.rttMs,
              d.droppedFrames,
              measured: d.protocol != 'rtmp' && d.protocol != 'rtmps',
            ),
          ),
          if (d.status == 'active' && (d.egressKbps ?? 0) > 0 && history.length >= 2) EgressChart(data: history),
        ],
      ),
    );
  }

  Widget _reader(Reader r) {
    final c = context.c;
    final srt = r.protocol == 'srt';
    final health = r.state == 'closed'
        ? (t('Disconnected'), c.textDim)
        : r.egressKbps > 0
        ? (t('Streaming'), c.success)
        : (t('Connected'), c.textMuted);
    final badge = switch (r.protocol) {
      'srt' => c.info,
      'rtmp' || 'rtmps' => c.accent,
      _ => c.textMuted,
    };
    final seconds = DateTime.now().millisecondsSinceEpoch ~/ 1000 - r.startedAtUnix;
    return Panel(
      padding: const EdgeInsets.all(14),
      child: Gap(
        children: [
          Row(
            spacing: 10,
            children: [
              Tag(r.protocol.isEmpty ? 'N/A' : r.protocol.toUpperCase(), color: badge),
              Expanded(child: Strong(r.sourceIp.isEmpty ? 'N/A' : r.sourceIp, maxLines: 1)),
              Tag(health.$1, color: health.$2),
            ],
          ),
          _grid(
            _transport(
              r.egressKbps,
              r.packetLossPct,
              r.rttMs,
              r.droppedFrames,
              measured: srt,
              uptime: r.startedAtUnix > 0 ? formatViewerUptime(seconds) : 'N/A',
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Gap(
      children: [
        _ingress(t('Primary Ingress'), s.primary),
        _ingress(t('Backup Ingress'), s.backup, backup: true),
        const SizedBox(height: 4),
        Strong(t('Destination Health'), size: 15),
        if (s.destinations.isEmpty)
          Panel(child: Muted(t('No destinations configured'), align: TextAlign.center)),
        for (final d in s.destinations) _destination(d),
        const SizedBox(height: 4),
        Strong(t('Viewer Health'), size: 15),
        if (s.readers.isEmpty) Panel(child: Muted(t('No active viewers'), align: TextAlign.center)),
        for (final r in s.readers) _reader(r),
      ],
    );
  }
}

/// h:mm:ss above an hour, mm:ss below.
String formatViewerUptime(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  final h = total ~/ 3600;
  final rest = formatElapsed(total % 3600);
  return h > 0 ? '$h:$rest' : rest;
}

class EgressChart extends StatelessWidget {
  const EgressChart({super.key, required this.data});

  final List<double> data;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final top = data.fold(1.0, (a, b) => a > b ? a : b);
    return SizedBox(
      height: 58,
      child: LineChart(
        duration: Duration.zero,
        LineChartData(
          minY: 0,
          maxY: top * 1.05,
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: top / 4,
            getDrawingHorizontalLine: (_) => FlLine(color: c.surfaceBorder, strokeWidth: 0.5),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipColor: (_) => c.surfaceHover,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    s.y >= 10000 ? '${(s.y / 1000).toStringAsFixed(1)} Mbps' : '${s.y.round()} Kbps',
                    TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.text),
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [for (var i = 0; i < data.length; i++) FlSpot(i.toDouble(), data[i])],
              color: c.accent,
              barWidth: 1.5,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(show: true, color: c.accent.withValues(alpha: 0.07)),
            ),
          ],
        ),
      ),
    );
  }
}
