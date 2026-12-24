import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../components/copy_field.dart';
import '../../components/ui/widgets.dart';
import '../../contexts/scope.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/billing.dart';
import '../../utils/format.dart';
import '../main/hooks/elapsed.dart' show formatElapsed;

class UsdtPaymentStep extends StatefulWidget {
  const UsdtPaymentStep({super.key, required this.orderId, required this.crypto, required this.onPaid});

  final String orderId;
  final CryptoPayment crypto;
  final VoidCallback onPaid;

  @override
  State<UsdtPaymentStep> createState() => _UsdtPaymentStepState();
}

class _UsdtPaymentStepState extends State<UsdtPaymentStep> {
  static const _pollInterval = Duration(seconds: 5);

  /// After the fixed-rate window closes the customer may already have sent the
  /// funds; keep asking for half an hour.
  static const _grace = Duration(minutes: 30);

  /// The fixed-rate window NOWPayments gives a payment. A device clock behind
  /// the server would otherwise show more time than the customer has.
  static const _window = Duration(minutes: 10);

  late final DateTime _expiresAt;
  late final Timer _timer;
  DateTime _lastPoll = DateTime.fromMillisecondsSinceEpoch(0);
  Duration _remaining = Duration.zero;

  /// Failed stays on screen, so the buyer is not invited to send the same USDT
  /// again.
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final left = parseDate(widget.crypto.expiresAt)?.difference(now) ?? _window;
    _remaining = left > _window ? _window : (left.isNegative ? Duration.zero : left);
    _expiresAt = now.add(_remaining);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _tick() {
    final now = DateTime.now();
    final left = _expiresAt.difference(now);
    setState(() => _remaining = left.isNegative ? Duration.zero : left);
    if (now.isAfter(_expiresAt.add(_grace))) return _timer.cancel();
    if (now.difference(_lastPoll) < _pollInterval) return;
    _lastPoll = now;
    unawaited(_poll());
  }

  Future<void> _poll() async {
    try {
      final status = await context.api.getOrderStatus(widget.orderId);
      if (!mounted || !_timer.isActive) return;
      if (status != 'paid' && status != 'failed') return;
      _timer.cancel();
      if (status == 'paid') {
        widget.onPaid();
      } else {
        setState(() => _failed = true);
      }
    } catch (_) {
      // Asked again on the next interval.
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Gap(
      gap: 14,
      children: [
        Strong(t('Pay with USDT'), size: 17),
        InlineAlert(
          t('Network: TRON (TRC20) only — sending on another network loses the funds.'),
          color: c.warning,
        ),
        Muted(t('Send exactly the amount below — a different amount loses the funds too.')),
        CopyField(value: widget.crypto.amount, label: t('Amount (USDT)')),
        CopyField(value: widget.crypto.address, label: t('TRC20 address')),
        Center(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
            child: QrImageView(data: widget.crypto.address, size: 180, padding: EdgeInsets.zero),
          ),
        ),
        if (_failed)
          Muted(
            t('This payment did not go through. If you already sent USDT, do not send it again.'),
            color: c.danger,
            align: TextAlign.center,
          )
        else if (_remaining > Duration.zero)
          Muted('${t('Payment expires in')} ${formatElapsed(_remaining.inSeconds)}', align: TextAlign.center)
        else
          Muted(
            t('Time is up. If you already sent it, it will still be credited — check Invoices.'),
            color: c.warning,
            align: TextAlign.center,
          ),
      ],
    );
  }
}
