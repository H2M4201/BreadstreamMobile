import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/billing.dart';
import 'currency_switch.dart';
import 'payment_step.dart';
import 'pricing.dart';

/// Pops with the payment status, or null when closed without one.
class ExtraQuotaDialog extends StatefulWidget {
  const ExtraQuotaDialog({super.key});

  @override
  State<ExtraQuotaDialog> createState() => _ExtraQuotaDialogState();
}

class _ExtraQuotaDialogState extends State<ExtraQuotaDialog> {
  final _custom = TextEditingController();
  List<ProviderPrices> _prices = const [];
  String? _provider, _error;
  double? _preset;
  bool _loading = true, _paying = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await context.api.getBillingPrices();
      _prices = [
        for (final e in list)
          if (e.provider != cardProvider) e,
      ];
      _provider = _prices.firstOrNull?.provider;
      _preset = _prices.firstOrNull?.quota?.minPurchaseGb;
    } catch (_) {
      _error = t('Failed to load pricing');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final entry = _prices.where((e) => e.provider == _provider).firstOrNull ?? _prices.firstOrNull;
    final quota = entry?.quota;
    final num raw = _preset ?? int.tryParse(_custom.text) ?? 0;
    // Whole amounts go out as integers, the way the web client sends them.
    final num amount = raw == raw.round() ? raw.round() : raw;
    final valid = quota != null && amount >= quota.minPurchaseGb;
    return AppDialog(
      title: _paying ? t('Complete Payment') : t('Buy Extra Quota'),
      actions: _paying || quota == null
          ? const []
          : [
              FilledButton(
                onPressed: valid ? () => setState(() => _paying = true) : null,
                child: Text(t('Continue')),
              ),
            ],
      child: _paying
          ? PaymentStep(
              create: (api) => api.createQuotaPayment(amount, entry!.provider),
              onBack: () => setState(() => _paying = false),
            )
          : Gap(
              gap: 14,
              children: [
                CurrencySwitch(
                  entries: _prices,
                  selected: entry?.provider,
                  onChanged: (v) => setState(() => _provider = v),
                ),
                if (_loading)
                  const CenteredSpinner()
                else if (_error != null)
                  InlineAlert(_error!, color: context.c.danger)
                else if (entry == null)
                  Muted(t('Online payment is not open yet.'), align: TextAlign.center)
                else if (quota == null)
                  Muted(t('Not available in this currency'), align: TextAlign.center)
                else
                  ..._form(entry, quota, amount, valid: valid),
              ],
            ),
    );
  }

  List<Widget> _form(ProviderPrices entry, QuotaPriceView quota, num amount, {required bool valid}) {
    final c = context.c;
    final presets = [
      for (final d in quota.volumeDiscounts)
        if (d.minGb >= quota.minPurchaseGb) d,
    ]..sort((a, b) => a.minGb.compareTo(b.minGb));
    final original = quota.pricePerGb * amount;
    final total = calculateEffectivePrice(quota.pricePerGb, amount, quota.volumeDiscounts);
    final off = original > 0 ? ((1 - total / original) * 100).round() : 0;
    final minimum = plainNumber(quota.minPurchaseGb);
    return [
      Muted('${t('Minimum purchase:')} $minimum GB'),
      if (presets.isNotEmpty)
        Row(
          spacing: 8,
          children: [
            for (final d in presets)
              Expanded(
                child: Semantics(
                  selected: _preset == d.minGb,
                  child: Panel(
                    radius: 10,
                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    color: _preset == d.minGb ? c.accentDim : null,
                    borderColor: _preset == d.minGb ? c.accent : null,
                    onTap: () => setState(() {
                      _preset = d.minGb;
                      _custom.clear();
                    }),
                    child: Column(
                      children: [
                        Strong('${plainNumber(d.minGb)} GB', maxLines: 1),
                        Muted('-${(d.discountPct * 100).round()}%', size: 11, color: c.success),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      Field(
        controller: _custom,
        label: t('Custom amount (GB)'),
        keyboard: TextInputType.number,
        onChanged: (_) => setState(() => _preset = null),
      ),
      if (valid)
        Panel(
          color: c.bg,
          child: Gap(
            gap: 4,
            children: [
              Muted(t('Price')),
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  if (off > 0)
                    Text(
                      formatMoney(entry.currency, original),
                      style: TextStyle(fontSize: 16, color: c.textDim, decoration: TextDecoration.lineThrough),
                    ),
                  Strong(formatMoney(entry.currency, total), size: 24),
                ],
              ),
              Muted(t('{0} per GB', {'0': formatMoney(entry.currency, quota.pricePerGb)}), size: 12),
              if (off > 0) Muted(t('{discountPct}% off', {'discountPct': off}), size: 12, color: c.success),
            ],
          ),
        )
      else if (amount > 0)
        Muted(t('Minimum purchase is {0} GB', {'0': minimum}), color: c.danger),
    ];
  }
}
