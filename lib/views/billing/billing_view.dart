import 'dart:async';
import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../components/ui/confirm_dialog.dart';
import '../../components/ui/page_state.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/billing.dart';
import '../../types/session.dart';
import '../../utils/format.dart';
import '../../utils/format_bytes.dart';
import 'extra_quota_dialog.dart';
import 'plan_upgrade_dialog.dart';
import 'pricing.dart';
import 'pricing_table.dart';

class BillingView extends StatefulWidget {
  const BillingView({super.key});

  @override
  State<BillingView> createState() => _BillingViewState();
}

class _BillingViewState extends State<BillingView> {
  final _pricingKey = GlobalKey();
  BillingInfo? _billing;
  bool _loading = true, _error = false;
  List<ProjectUsage> _usage = const [];
  bool _usageLoading = true, _usageError = false;
  List<Invoice> _invoices = const [];

  /// Remounts the pricing table on Day when the empty pass list asks for it.
  int _pricingRound = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_loadAll());
  }

  Future<void> _loadAll() => Future.wait([_loadBilling(), _loadUsage(), _loadInvoices()]);

  Future<void> _loadBilling() async {
    var failed = false;
    try {
      _billing = await context.api.getBillingInfo();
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

  Future<void> _loadUsage() async {
    var failed = false;
    try {
      _usage = await context.api.getBillingUsageByProject();
    } catch (_) {
      failed = true;
    }
    if (mounted) {
      setState(() {
        _usageLoading = false;
        _usageError = failed;
      });
    }
  }

  Future<void> _loadInvoices() async {
    try {
      final list = await context.api.getInvoices();
      if (mounted) setState(() => _invoices = list);
    } catch (e) {
      debugPrint('invoices: $e');
    }
  }

  /// Opens a purchase dialog and reports how the payment ended.
  Future<void> _purchase(Widget dialog) async {
    final notify = context.notify;
    final status = await showDialog<String>(context: context, builder: (_) => dialog);
    if (status == 'success') {
      notify.success(t('Payment received. It can take a minute to show in your plan and invoices.'));
    } else if (status == 'failed') {
      notify.error(t('The payment was not completed.'));
    }
    // A payment can also finish after its dialog was closed.
    if (mounted) await Future.wait([_loadBilling(), _loadInvoices()]);
  }

  void _openPlans([BuyRequest? buy]) =>
      unawaited(_purchase(PlanUpgradeDialog(currentPlanTier: _billing?.planTier ?? 'free', initialBuy: buy)));

  Future<void> _setAutoRenew(bool enabled) async {
    final ok = await confirm(
      context,
      title: enabled ? t('Resume plan?') : t('Cancel plan?'),
      body: enabled
          ? t('Your paid plan will auto-renew at the end of the current billing period.')
          : t('Your plan stays active until the end of the current billing period, then reverts to Free.'),
      tone: enabled ? ConfirmTone.info : ConfirmTone.warning,
      confirmLabel: enabled ? t('Resume plan') : t('Cancel plan'),
      cancelLabel: t('Close'),
    );
    if (!ok || !mounted) return;
    final notify = context.notify;
    try {
      await context.api.setPlanAutoRenew(enabled);
      if (mounted) await _loadBilling();
      notify.success(enabled ? t('Plan auto-renew resumed') : t('Plan will not renew'));
    } catch (_) {
      notify.error(enabled ? t('Failed to resume plan') : t('Failed to cancel plan'));
    }
  }

  void _browsePricing() {
    setState(() => _pricingRound++);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _pricingKey.currentContext;
      if (target != null) {
        unawaited(Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 300)));
      }
    });
  }

  Widget _section(String? title, List<Widget> children, {Key? key}) => Panel(
    key: key,
    child: Gap(children: [if (title != null) Strong(title), ...children]),
  );

  @override
  Widget build(BuildContext context) {
    final b = _billing;
    return PageBody(
      title: t('Billing'),
      subtitle: t('Manage your plan and bandwidth quota.'),
      onRefresh: _loadAll,
      children: [
        Gap(
          gap: 14,
          children: [
            PageState(
              loading: _loading,
              error: _error,
              onRetry: () {
                setState(() => _loading = true);
                unawaited(_loadBilling());
              },
              builder: (_) => Gap(gap: 14, children: [_plan(b!), _passes(b), _bandwidth(b)]),
            ),
            _usageSection(),
            _section(t('Plans and passes'), key: _pricingKey, [
              PricingTable(
                key: ValueKey(_pricingRound),
                monthlyTier: b?.planTier ?? 'free',
                initialPeriod: _pricingRound > 0 ? Period.day : null,
                onBuy: _openPlans,
              ),
            ]),
            _section(t('Invoices'), [
              if (_invoices.isEmpty) Muted(t('No invoices yet.')),
              for (final inv in _invoices) _invoice(inv),
            ]),
            // Cancel/Resume owns monthly plans only: a pass ends on its own.
            if (b != null && b.planTier != 'free') _planStatus(b),
          ],
        ),
      ],
    );
  }

  Widget _plan(BillingInfo b) => _section(t('Current Plan'), [
    Text(
      planName(b.planTier),
      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: context.c.accent),
    ),
    Muted(
      b.planTier == 'free' || b.planExpiresAt == null
          ? t('No expiry')
          : t('Monthly plan · until {untilDate}', {'untilDate': formatDate(b.planExpiresAt)}),
    ),
    OutlinedButton(onPressed: _openPlans, child: Text(t('Adjust plan'))),
  ]);

  Widget _passes(BillingInfo b) {
    final c = context.c;
    return _section(t('Passes'), [
      if (b.passes.isEmpty) ...[
        Muted(t('A pass adds data and raises your limits on top of the monthly plan.')),
        OutlinedButton(onPressed: _browsePricing, child: Text(t('Get a pass'))),
      ],
      for (final p in b.passes)
        Gap(
          gap: 6,
          children: [
            Row(
              children: [
                Expanded(child: Text(passLabel(p.passType), style: const TextStyle(fontSize: 13))),
                Muted(t('{0} of {1}', {'0': formatBytes(p.usedBytes), '1': formatBytes(p.dataBytes)}), size: 12),
              ],
            ),
            LinearProgressIndicator(
              value: p.dataBytes > 0 ? min(1, p.usedBytes / p.dataBytes) : 0,
              minHeight: 6,
              color: c.warning,
              borderRadius: BorderRadius.circular(3),
            ),
            // A pass ends at a time, not at midnight.
            Muted(t('until {0}', {'0': _moment(p.endsAt)}), size: 12),
          ],
        ),
      if (b.recentPasses.isNotEmpty) Divider(height: 1, color: c.surfaceBorder),
      for (final p in b.recentPasses)
        Muted(
          '${passLabel(p.passType)} · ${p.revokedAt != null ? t('revoked') : t('ended {0}', {'0': formatDate(p.endsAt)})}',
          size: 12,
          color: c.textDim,
        ),
    ]);
  }

  static String _moment(String iso) {
    final d = parseDate(iso);
    return d == null ? '—' : DateFormat.yMMMd(i18n.locale).add_Hm().format(d);
  }

  Widget _bandwidth(BillingInfo b) {
    final c = context.c;
    final q = b.quota;
    final passUsed = b.passes.fold(0, (n, p) => n + p.usedBytes);
    // Pass bytes are charged first, so the plan figure alone understates what
    // was used.
    final used = ((q.usedBytes + passUsed) / 1e9).toStringAsFixed(1);
    final total = (q.availableBytes / 1e9).toStringAsFixed(0);
    // Same-server hops were never billed.
    final free = _usage.fold(0, (n, r) => n + r.freeBytes);
    String gb(num bytes) => '${max(0, bytes / 1e9).toStringAsFixed(1)} GB';
    final segments = [
      (t('Plan'), c.accent, q.planBytes, q.planUsedBytes, q.planBytes - q.planUsedBytes),
      if (q.extraBytes > 0)
        (t('Extra Quota'), c.success, q.extraBytes, q.extraUsedBytes, q.extraBytes - q.extraUsedBytes),
      // passBytes is what is left across live passes.
      if (q.passBytes > 0) (t('Pass'), c.warning, passUsed + q.passBytes, passUsed, q.passBytes),
    ];
    final shown = segments.where((s) => s.$3 > 0).toList();
    return _section(t('Monthly Bandwidth'), [
      Muted('$used GB / $total GB ${t('used')}'),
      if (shown.isNotEmpty)
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 12,
            child: Row(
              spacing: 2,
              children: [
                for (final (_, color, size, usedBytes, _) in shown)
                  Expanded(
                    flex: max(1, size ~/ 1000000),
                    child: LinearProgressIndicator(
                      value: (usedBytes / size).clamp(0, 1),
                      minHeight: 12,
                      color: color,
                      backgroundColor: color.withValues(alpha: 0.2),
                    ),
                  ),
              ],
            ),
          ),
        ),
      for (final (label, color, _, _, left) in segments)
        Row(
          spacing: 8,
          children: [Dot(color, size: 10), Muted('$label: ${gb(left)} ${t('available')}', size: 12)],
        ),
      if (free > 0) ...[
        Row(
          spacing: 8,
          children: [
            Dot(c.textDim, size: 10),
            Muted('${t('Free (same server)')}: ${formatBytes(free)}', size: 12),
          ],
        ),
        Muted(
          t('Traffic between projects on the same server never leaves it, so it is not billed.'),
          size: 11,
          color: c.textDim,
        ),
      ],
      OutlinedButton(onPressed: () => _purchase(const ExtraQuotaDialog()), child: Text(t('Buy more'))),
    ]);
  }

  Widget _usageSection() {
    final c = context.c;
    final total = _usage.fold(0, (n, r) => n + r.billedBytes);
    return _section(t('Usage by project'), [
      PageState(
        loading: _usageLoading,
        error: _usageError,
        onRetry: () {
          setState(() => _usageLoading = true);
          unawaited(_loadUsage());
        },
        builder: (_) => Gap(
          gap: 14,
          children: [
            if (_usage.isEmpty) Muted(t('No traffic this period')),
            for (final r in _usage)
              Gap(
                gap: 5,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Flexible(
                        child: Text(
                          r.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Tag(r.product == 'breadplay' ? t('Play') : t('Stream')),
                      const Spacer(),
                      Strong(formatBytes(r.billedBytes), size: 12),
                    ],
                  ),
                  LinearProgressIndicator(
                    value: total > 0 ? min(1, r.billedBytes / total) : 0,
                    minHeight: 6,
                    borderRadius: BorderRadius.circular(3),
                    backgroundColor: c.surfaceBorder,
                  ),
                  if (r.freeBytes > 0)
                    Muted(t('{0} free (same server)', {'0': formatBytes(r.freeBytes)}), size: 11),
                ],
              ),
          ],
        ),
      ),
    ]);
  }

  Widget _invoice(Invoice inv) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(inv.description, style: const TextStyle(fontSize: 13)),
            Muted(formatDate(inv.date), size: 12),
          ],
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Strong('${plainNumber(inv.amount)} ${inv.currency}', size: 13),
          Muted(
            switch (inv.status) {
              'paid' => t('Paid'),
              'pending' => t('Pending'),
              'failed' => t('Failed'),
              'refunded' => t('Refunded'),
              final s => s,
            },
            size: 12,
            color: switch (inv.status) {
              'paid' => context.c.success,
              'failed' => context.c.danger,
              _ => null,
            },
          ),
        ],
      ),
    ],
  );

  Widget _planStatus(BillingInfo b) {
    final until = formatDate(b.planExpiresAt);
    return _section(t('Plan Status'), [
      Muted(
        b.planAutoRenew
            ? t('Your {0} plan is active until {untilDate}.', {'0': planName(b.planTier), 'untilDate': until})
            : t('Your plan will revert to Free on {untilDate}.', {'untilDate': until}),
      ),
      OutlinedButton(
        onPressed: () => _setAutoRenew(!b.planAutoRenew),
        child: Text(b.planAutoRenew ? t('Cancel plan') : t('Resume plan')),
      ),
    ]);
  }
}
