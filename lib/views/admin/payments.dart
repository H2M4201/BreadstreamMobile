import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/billing.dart';
import '../../utils/format.dart';
import '../billing/pricing.dart' show plainNumber;
import 'admin_common.dart';

String describeOrder(AdminPaymentOrder o) => switch (o.orderType) {
  'plan_subscription' => o.planTier == null ? 'plan' : '${o.planTier} plan',
  'extra_quota' => o.amountGb == null ? 'extra quota' : '${plainNumber(o.amountGb!)} GB quota',
  final other => other,
};

class AdminPayments extends StatefulWidget {
  const AdminPayments({super.key});

  @override
  State<AdminPayments> createState() => _AdminPaymentsState();
}

class _AdminPaymentsState extends State<AdminPayments> {
  List<AdminPaymentOrder> _orders = const [];
  bool _loading = true, _error = false;
  String? _revoking;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    var failed = false;
    try {
      _orders = await context.api.getAdminPayments(100);
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _loading = false;
        _error = failed;
      });
    }
  }

  Future<void> _revoke(AdminPaymentOrder o) async {
    final ok = await confirm(
      context,
      title: t('Revoke this payment?'),
      body: t('The user loses the plan or quota it bought.'),
      tone: ConfirmTone.danger,
      confirmLabel: t('Revoke'),
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    setState(() => _revoking = o.id);
    try {
      await context.api.revokePayment(o.id);
      notify.success(t('Payment revoked.'));
      if (mounted) await _load();
    } catch (e) {
      notify.error(errorText(e, t('Failed to revoke payment')));
    }
    if (mounted) setState(() => _revoking = null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Gap(
      gap: 14,
      children: [
        AdminHeader(
          t('Payments'),
          subtitle: t('Recent orders. Revoking a paid order refunds it and takes back the plan or quota it bought.'),
        ),
        PageState(
          loading: _loading,
          error: _error,
          onRetry: () {
            setState(() => _loading = true);
            unawaited(_load());
          },
          isEmpty: _orders.isEmpty,
          empty: EmptyState(title: t('No payments yet')),
          builder: (_) => Gap(
            gap: 10,
            children: [
              for (final o in _orders)
                Panel(
                  padding: const EdgeInsets.all(14),
                  child: Gap(
                    gap: 6,
                    children: [
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(child: Strong('${plainNumber(o.amount)} ${o.currency}')),
                          Tag(
                            capitalized(o.status),
                            color: switch (o.status) {
                              'paid' => c.success,
                              'refunded' => c.warning,
                              'failed' => c.danger,
                              _ => c.info,
                            },
                          ),
                        ],
                      ),
                      Muted('${describeOrder(o)} · ${o.provider}', size: 12),
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Muted(
                              '${formatDateTime(o.createdAt)} · ${t('User')} ${shortId(o.userId)}',
                              size: 11,
                            ),
                          ),
                          if (o.status == 'paid')
                            TextButton(
                              onPressed: _revoking == o.id ? null : () => _revoke(o),
                              style: TextButton.styleFrom(foregroundColor: c.danger),
                              child: Text(t('Revoke')),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
