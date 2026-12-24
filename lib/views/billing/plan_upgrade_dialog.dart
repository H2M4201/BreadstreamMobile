import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../i18n.dart';
import 'payment_step.dart';
import 'pricing.dart';
import 'pricing_table.dart';

/// Pops with the payment status, or null when closed without one.
class PlanUpgradeDialog extends StatefulWidget {
  const PlanUpgradeDialog({super.key, required this.currentPlanTier, this.initialBuy});

  final String currentPlanTier;

  /// Jumps straight to payment for a card picked on the page.
  final BuyRequest? initialBuy;

  @override
  State<PlanUpgradeDialog> createState() => _PlanUpgradeDialogState();
}

class _PlanUpgradeDialogState extends State<PlanUpgradeDialog> {
  late BuyRequest? _buy = widget.initialBuy;

  @override
  Widget build(BuildContext context) {
    final buy = _buy;
    return AppDialog(
      title: buy == null ? t('Select Plan') : t('Complete Payment'),
      child: buy == null
          ? PricingTable(monthlyTier: widget.currentPlanTier, onBuy: (r) => setState(() => _buy = r))
          : PaymentStep(
              create: (api) => buy.period == Period.month
                  ? api.createPlanPayment(buy.tier, buy.provider)
                  : api.createPassPayment(buy.tier, buy.period.name, buy.provider),
              onBack: () => setState(() => _buy = null),
            ),
    );
  }
}
