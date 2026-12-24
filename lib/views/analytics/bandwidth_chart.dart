import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import 'usage_buckets.dart';

class BandwidthChart extends StatelessWidget {
  const BandwidthChart({super.key, required this.buckets, required this.cumulative, required this.quotaGB});

  final List<UsageBucket> buckets;
  final bool cumulative;
  final double quotaGB;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    var sumIn = 0.0, sumOut = 0.0;
    final points = [
      for (final b in buckets)
        if (cumulative) (sumIn += b.bytesIn / 1e9, sumOut += b.bytesOut / 1e9) else (b.bytesIn / 1e9, b.bytesOut / 1e9),
    ];
    final showQuota = cumulative && quotaGB > 0;
    var top = points.fold(0.0, (m, p) => max(m, max(p.$1, p.$2)));
    if (showQuota) top = max(top, quotaGB);
    if (top == 0) top = 1;
    final axis = TextStyle(fontSize: 10, color: c.textMuted);
    LineChartBarData line(double Function((double, double)) y, Color color) => LineChartBarData(
      spots: [for (final (i, p) in points.indexed) FlSpot(i.toDouble(), y(p))],
      color: color,
      barWidth: 2,
      dotData: const FlDotData(show: false),
      belowBarData: BarAreaData(
        show: true,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.3), color.withValues(alpha: 0)],
        ),
      ),
    );
    Widget legend(Color color, String label) =>
        Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [Dot(color), Muted(label, size: 12)]);
    return Gap(
      children: [
        Wrap(
          spacing: 16,
          children: [
            legend(c.accent, t('Ingress')),
            legend(c.success, t('Egress')),
            if (showQuota) legend(c.danger, t('Quota')),
          ],
        ),
        SizedBox(
          height: 190,
          child: LineChart(
            LineChartData(
              minY: 0,
              maxY: top * 1.1,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => FlLine(color: c.surfaceBorder, strokeWidth: 1, dashArray: [3, 3]),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 54,
                    getTitlesWidget: (v, meta) => v == meta.max
                        ? const SizedBox.shrink()
                        : SideTitleWidget(
                            meta: meta,
                            child: Text('${meta.formattedValue} GB', style: axis),
                          ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: max(1, (buckets.length / 5).ceil()).toDouble(),
                    maxIncluded: false,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                      child: Text(buckets[v.toInt()].label, style: axis),
                    ),
                  ),
                ),
              ),
              extraLinesData: ExtraLinesData(
                horizontalLines: [
                  if (showQuota) HorizontalLine(y: quotaGB, color: c.danger, strokeWidth: 1, dashArray: [6, 4]),
                ],
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipColor: (_) => c.surfaceHover,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(
                        '${s.barIndex == 0 ? '${buckets[s.x.toInt()].label}\n' : ''}'
                        '${s.barIndex == 0 ? t('Ingress') : t('Egress')}: ${s.y.toStringAsFixed(2)} GB',
                        TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: s.barIndex == 0 ? c.accent : c.success,
                        ),
                      ),
                  ],
                ),
              ),
              lineBarsData: [line((p) => p.$1, c.accent), line((p) => p.$2, c.success)],
            ),
          ),
        ),
      ],
    );
  }
}
