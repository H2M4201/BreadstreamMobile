import 'package:intl/intl.dart';

import '../../i18n.dart';
import '../../types/billing.dart';
import '../../types/pricing.dart';
import '../../utils/format_bytes.dart';

enum Period {
  day,
  week,
  month;

  String get label => switch (this) {
    day => t('Day'),
    week => t('Week'),
    month => t('Month'),
  };

  String get suffix => switch (this) {
    day => t('/day'),
    week => t('/week'),
    month => t('/month'),
  };

  Map<String, PricingRow> rows(Pricing p) => switch (this) {
    day => p.day,
    week => p.week,
    month => p.month,
  };
}

/// Card payments (sandbox). Kept out of the currency switch: it only sells the
/// monthly Starter plan.
const cardProvider = 'paddle_sandbox';

/// The table opens in the reader's currency: VND for Vietnamese, USD otherwise.
String localeCurrency() => i18n.isVietnamese ? 'VND' : 'USD';

/// Brand names, so no translation; unknown tiers fall back to their id.
const _planNames = {
  'free': 'Free',
  'starter': 'Starter',
  'standard': 'Standard',
  'pro': 'Pro',
  'business': 'Business',
};

String planName(String tier) => _planNames[tier] ?? tier;

/// plan_limits.priority order.
const _rank = {'free': 0, 'starter': 1, 'standard': 2, 'pro': 3, 'business': 4};

/// Money always uses the currency the chosen provider charges, so the price on
/// screen is the price on the invoice.
String formatMoney(String currency, num amount) =>
    NumberFormat.simpleCurrency(locale: i18n.locale, name: currency).format(amount);

/// 50.0 → "50", 0.5 → "0.5".
String plainNumber(num v) => v == v.roundToDouble() ? '${v.round()}' : '$v';

/// Month: the monthly plan in force is "Current plan", a lower tier is
/// "Included", a higher tier is for sale. Day/week is always for sale. A missing
/// price with a provider configured means the currency is below the provider
/// minimum; no provider at all disables every Buy.
({String label, bool disabled}) buyState(
  Period period,
  String tier,
  String monthlyTier,
  double? price, {
  required bool canPay,
  required String currency,
}) {
  if (period == Period.month) {
    final rank = _rank[tier] ?? 0, current = _rank[monthlyTier] ?? 0;
    if (rank == current) return (label: t('Current plan'), disabled: true);
    if (rank < current) return (label: t('Included'), disabled: true);
  }
  if (price == null && canPay) return (label: t('Not available in {currency}', {'currency': currency}), disabled: true);
  return (label: t('Buy'), disabled: !canPay);
}

/// Identical to the server's calculateEffectivePrice: the total shown must
/// equal the amount CreateQuotaPayment stores.
double calculateEffectivePrice(double basePricePerGB, num amountGB, List<VolumeDiscount> discounts) {
  final discount = discounts.where((d) => amountGB >= d.minGb).firstOrNull?.discountPct ?? 0;
  return basePricePerGB * (1 - discount) * amountGB;
}

/// -1 seconds = unlimited, 0 = no recording; otherwise "6 h each" plus how long
/// recordings are kept and how much storage the tier has.
String recordingLabel(int seconds, int retentionDays, int storageBytes) {
  if (seconds == 0) return t('No');
  final duration = seconds < 3600
      ? t('{0} min', {'0': (seconds / 60).round()})
      : t('{0} h', {'0': (seconds / 3600).round()});
  final length = seconds < 0 ? t('Unlimited length') : t('{0} each', {'0': duration});
  return '$length · ${t('kept {retentionDays} days', {'retentionDays': retentionDays})} · ${formatBytes(storageBytes)}';
}

/// "Starter · day pass" for a `<tier>:<day|week>` pass type.
String passLabel(String passType) {
  final [tier, ...rest] = passType.split(':');
  return t('{name} · {length} pass', {
    'name': planName(tier),
    'length': rest.firstOrNull == 'week' ? t('week') : t('day'),
  });
}
