import '../utils/json.dart';

/// GET /api/pricing: one row per tier per period.
class PricingRow {
  PricingRow.fromJson(Json j)
    : price = {for (final e in (j['price'] as Json? ?? {}).entries) e.key: (e.value as num).toDouble()},
      dataGB = j.dbl('dataGB'),
      destinations = j.integer('destinations'),
      inputs = j.integer('inputs'),
      srt = j.boolean('srt'),
      recordingSeconds = j.integer('recordingSeconds'),
      retentionDays = j.integer('retentionDays'),
      storageBytes = j.integer('storageBytes');

  /// Absent for a currency the row has no price in.
  final Map<String, double> price;
  final double dataGB;
  final int destinations, inputs;
  final bool srt;

  /// Recording limit: -1 seconds unlimited, 0 none.
  final int recordingSeconds, retentionDays, storageBytes;
}

class Pricing {
  Pricing.fromJson(Json j)
    : currencies = j.strings('currencies'),
      usdMinimum = j.dbl('usdMinimum'),
      tiers = j.strings('tiers'),
      month = _rows(j['month']),
      day = _rows(j['day']),
      week = _rows(j['week']);

  static Map<String, PricingRow> _rows(Object? v) => {
    for (final e in (v as Json? ?? {}).entries) e.key: PricingRow.fromJson(e.value as Json),
  };

  /// Only currencies with a registered provider; empty means payments are off.
  final List<String> currencies;
  final double usdMinimum;

  /// Ordered by plan_limits.priority, which the Buy states compare against.
  final List<String> tiers;
  final Map<String, PricingRow> month, day, week;
}
