import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../components/ui/widgets.dart';
import '../../i18n.dart';
import '../../theme/palette.dart';
import '../../types/billing.dart';
import '../../utils/config.dart';

/// Result the control plane puts on its return address,
/// `{base}/#/billing?payment_status=<status>&order_id=<id>`. An empty string is
/// the billing page without a result; null is any other page.
String? paymentStatusOf(String url) {
  final fragment = Uri.tryParse(url)?.fragment ?? '';
  if (!fragment.startsWith('/billing')) return null;
  return Uri.parse(fragment).queryParameters['payment_status'] ?? '';
}

/// Hosted checkout. A provider with form fields expects a POST, which the
/// system browser cannot be asked to make, so checkout runs in a web view that
/// closes itself when the provider returns to Billing.
class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key, required this.intent});

  final PaymentProviderIntent intent;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  late final WebViewController _controller;
  bool _loading = true, _done = false;

  @override
  void initState() {
    super.initState();
    final intent = widget.intent;
    final post = intent.fields.isNotEmpty;
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (r) => _returned(r.url) ? NavigationDecision.prevent : NavigationDecision.navigate,
          onUrlChange: (change) => _returned(change.url ?? ''),
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
        ),
      )
      ..loadRequest(
        Uri.parse(apiOrigin).resolve(intent.checkoutUrl),
        method: post ? LoadRequestMethod.post : LoadRequestMethod.get,
        headers: post ? const {'Content-Type': 'application/x-www-form-urlencoded'} : const {},
        body: post ? Uint8List.fromList(utf8.encode(Uri(queryParameters: intent.fields).query)) : null,
      );
  }

  bool _returned(String url) {
    final status = paymentStatusOf(url);
    if (status == null) return false;
    if (!_done && mounted) {
      _done = true;
      Navigator.pop(context, status);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.c.bg,
    appBar: AppBar(
      backgroundColor: context.c.bg,
      title: Text(t('Complete Payment')),
      leading: CloseButton(onPressed: () => Navigator.pop(context)),
    ),
    body: SafeArea(
      child: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading) const Center(child: Spinner()),
        ],
      ),
    ),
  );
}
