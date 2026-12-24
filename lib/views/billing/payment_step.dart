import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/billing.dart';
import '../../utils/api.dart';
import '../../utils/breadstream.dart';
import 'checkout_page.dart';
import 'usdt_payment_step.dart';

/// Creates the payment, then offers the provider's way to pay. Pops the
/// surrounding dialog with the payment status once one is known.
class PaymentStep extends StatefulWidget {
  const PaymentStep({super.key, required this.create, required this.onBack});

  final Future<PaymentProviderIntent> Function(BreadstreamService api) create;
  final VoidCallback onBack;

  @override
  State<PaymentStep> createState() => _PaymentStepState();
}

class _PaymentStepState extends State<PaymentStep> {
  PaymentProviderIntent? _intent;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_create());
  }

  Future<void> _create() async {
    try {
      final intent = await widget.create(context.api);
      if (mounted) setState(() => _intent = intent);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e is ApiException && e.message.isNotEmpty
            ? e.message
            : t('Failed to create payment. Please try again.'),
      );
    }
  }

  Future<void> _checkout(PaymentProviderIntent intent) async {
    final status = await Navigator.of(context, rootNavigator: true).push<String>(
      MaterialPageRoute(fullscreenDialog: true, builder: (_) => CheckoutPage(intent: intent)),
    );
    if (status != null && status.isNotEmpty && mounted) Navigator.pop(context, status);
  }

  @override
  Widget build(BuildContext context) {
    final intent = _intent;
    return Gap(
      gap: 16,
      children: [
        if (_error != null)
          InlineAlert(_error!, color: context.c.danger)
        else if (intent == null)
          const CenteredSpinner()
        else if (intent.crypto case final crypto?)
          UsdtPaymentStep(
            orderId: intent.orderId,
            crypto: crypto,
            onPaid: () => Navigator.pop(context, 'success'),
          )
        else
          FilledButton(
            onPressed: () => _checkout(intent),
            child: Text(t('Pay with {name}', {'name': intent.displayName})),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: widget.onBack, child: Text(t('Back'))),
        ),
      ],
    );
  }
}
