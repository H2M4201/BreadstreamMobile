import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../i18n.dart';
import '../../types/billing.dart';

String _method(String provider) => switch (provider) {
  'sepay' => t('Bank transfer'),
  'nowpayments' => t('USDT'),
  _ => provider,
};

/// Only shown when more than one provider is configured: one provider means one
/// currency and nothing to choose.
class CurrencySwitch extends StatelessWidget {
  const CurrencySwitch({super.key, required this.entries, required this.selected, required this.onChanged});

  final List<ProviderPrices> entries;
  final String? selected;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => entries.length < 2
      ? const SizedBox.shrink()
      : Segments<String?>(
          expand: true,
          options: [for (final e in entries) (e.provider, '${e.currency} · ${_method(e.provider)}')],
          value: selected,
          onChanged: (v) => onChanged(v!),
        );
}
