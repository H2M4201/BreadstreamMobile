import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/billing.dart';
import '../../types/pricing.dart';
import 'currency_switch.dart';
import 'pricing.dart';

typedef BuyRequest = ({String tier, Period period, String provider});

class PricingTable extends StatefulWidget {
  const PricingTable({super.key, required this.monthlyTier, required this.onBuy, this.initialPeriod});

  /// The plan in force, which is the pass tier while a pass runs.
  final String monthlyTier;
  final ValueChanged<BuyRequest> onBuy;

  /// Preselects a period; the user's own choice then owns it and is remembered.
  final Period? initialPeriod;

  @override
  State<PricingTable> createState() => _PricingTableState();
}

class _PricingTableState extends State<PricingTable> {
  static const _periodKey = 'bs.pricing.period';

  Pricing? _pricing;
  List<ProviderPrices> _prices = const [];
  double? _cardPrice;
  String? _provider;
  bool _loading = true, _failed = false;
  late Period _period = widget.initialPeriod ?? Period.month;

  @override
  void initState() {
    super.initState();
    if (widget.initialPeriod == null) unawaited(_restorePeriod());
    unawaited(_load());
  }

  Future<void> _restorePeriod() async {
    final saved = (await SharedPreferences.getInstance()).getString(_periodKey);
    final period = Period.values.where((p) => p.name == saved).firstOrNull;
    if (period != null && mounted) setState(() => _period = period);
  }

  Future<void> _choosePeriod(Period p) async {
    setState(() => _period = p);
    await (await SharedPreferences.getInstance()).setString(_periodKey, p.name);
  }

  Future<void> _load() async {
    final api = context.api;
    var failed = false;
    try {
      final (table, list) = await (api.getPricing(), api.getBillingPrices()).wait;
      _pricing = table;
      _cardPrice = list.where((e) => e.provider == cardProvider).firstOrNull?.plans['starter'];
      _prices = [
        for (final e in list)
          if (e.provider != cardProvider) e,
      ];
      _provider ??= (_prices.where((e) => e.currency == localeCurrency()).firstOrNull ?? _prices.firstOrNull)?.provider;
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _failed = failed;
      });
    }
  }

  void _retry() {
    setState(() => _loading = true);
    unawaited(_load());
  }

  @override
  Widget build(BuildContext context) {
    final entry = _prices.where((e) => e.provider == _provider).firstOrNull ?? _prices.firstOrNull;
    return Gap(
      gap: 14,
      children: [
        Segments(
          expand: true,
          options: [for (final p in Period.values) (p, p.label)],
          value: _period,
          onChanged: _choosePeriod,
        ),
        CurrencySwitch(
          entries: _prices,
          selected: entry?.provider,
          onChanged: (v) => setState(() => _provider = v),
        ),
        PageState(
          loading: _loading,
          error: _failed,
          onRetry: _retry,
          builder: (_) {
            final pricing = _pricing!;
            final rows = _period.rows(pricing);
            return Gap(
              gap: 14,
              children: [
                for (final tier in pricing.tiers)
                  if (rows[tier] case final row?) _card(tier, row, entry),
                if (pricing.currencies.isEmpty)
                  Muted(t('Online payment is not open yet.'), align: TextAlign.center),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _card(String tier, PricingRow row, ProviderPrices? entry) {
    final c = context.c;
    // Show the price in the selected provider's currency; with no provider
    // (payments off) show the reader's currency, or the other one.
    final preferred = localeCurrency();
    final currency =
        entry?.currency ?? (row.price.containsKey(preferred) ? preferred : (preferred == 'VND' ? 'USD' : 'VND'));
    final price = row.price[currency];
    final state = buyState(_period, tier, widget.monthlyTier, price, canPay: entry != null, currency: currency);
    final card = _cardPrice;
    final sellsByCard =
        tier == 'starter' &&
        _period == Period.month &&
        card != null &&
        !buyState(_period, tier, widget.monthlyTier, card, canPay: true, currency: 'USD').disabled;
    final data = plainNumber(row.dataGB);
    return Opacity(
      // Not sold in this currency: dim the card so it reads as out of reach.
      opacity: price == null && entry != null ? 0.45 : 1,
      child: Panel(
        color: c.bg,
        borderColor: tier == 'standard' ? c.accent : null,
        child: Gap(
          gap: 10,
          children: [
            Row(
              children: [
                Expanded(child: SectionLabel(planName(tier))),
                if (tier == 'standard') Tag(t('Recommended'), color: c.accent),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              spacing: 6,
              children: [
                Text(
                  price == null ? '—' : formatMoney(currency, price),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: tier == widget.monthlyTier ? c.accent : c.text,
                  ),
                ),
                Muted(_period.suffix, size: 12),
              ],
            ),
            Divider(height: 1, color: c.surfaceBorder),
            Column(
              children: [
                KeyValue(
                  t('Data'),
                  _period == Period.month ? t('{0} GB / month', {'0': data}) : t('{0} GB', {'0': data}),
                ),
                KeyValue(t('Destinations'), t('{0} per input', {'0': row.destinations})),
                KeyValue(t('Concurrent inputs'), '${row.inputs}'),
                KeyValue(t('SRT ingest'), row.srt ? t('Yes') : t('No')),
                KeyValue(t('Recording'), recordingLabel(row.recordingSeconds, row.retentionDays, row.storageBytes)),
              ],
            ),
            FilledButton(
              onPressed: state.disabled || entry == null
                  ? null
                  : () => widget.onBuy((tier: tier, period: _period, provider: entry.provider)),
              child: Text(state.label),
            ),
            if (sellsByCard)
              OutlinedButton(
                onPressed: () => widget.onBuy((tier: tier, period: _period, provider: cardProvider)),
                child: Text(t('Pay by card (sandbox) · {0}', {'0': formatMoney('USD', card)})),
              ),
          ],
        ),
      ),
    );
  }
}
