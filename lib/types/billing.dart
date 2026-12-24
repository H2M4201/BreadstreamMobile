import '../utils/json.dart';

class PaymentProviderInfo {
  PaymentProviderInfo.fromJson(Json j) : id = j.str('id'), displayName = j.str('display_name');

  final String id, displayName;
}

class VolumeDiscount {
  const VolumeDiscount({required this.minGb, required this.discountPct});
  VolumeDiscount.fromJson(Json j) : minGb = j.dbl('min_gb'), discountPct = j.dbl('discount_pct');

  final double minGb, discountPct;
}

class QuotaPriceView {
  QuotaPriceView.fromJson(Json j)
    : pricePerGb = j.dbl('price_per_gb'),
      minPurchaseGb = j.dbl('min_purchase_gb'),
      volumeDiscounts = j.list('volume_discounts', VolumeDiscount.fromJson);

  final double pricePerGb, minPurchaseGb;
  final List<VolumeDiscount> volumeDiscounts;
}

/// GET /api/billing/prices: one entry per configured provider, priced in the
/// currency that provider charges. Plans missing a row in that currency are
/// absent from [plans]; [quota] is null when the plan has no quota price.
class ProviderPrices {
  ProviderPrices.fromJson(Json j)
    : provider = j.str('provider'),
      currency = j.str('currency'),
      plans = {for (final e in (j['plans'] as Json? ?? {}).entries) e.key: (e.value as num).toDouble()},
      quota = j.obj('quota', QuotaPriceView.fromJson);

  final String provider, currency;
  final Map<String, double> plans;
  final QuotaPriceView? quota;
}

/// GET /api/billing/usage-by-project: one owned project's bytes for the period.
class ProjectUsage {
  ProjectUsage.fromJson(Json j)
    : projectId = j.str('projectId'),
      name = j.str('name'),
      product = j.str('product'),
      billedBytes = j.integer('billedBytes'),
      freeBytes = j.integer('freeBytes');

  final String projectId, name, product;
  final int billedBytes, freeBytes;
}

class CryptoPayment {
  CryptoPayment.fromJson(Json j)
    : address = j.str('address'),
      amount = j.str('amount'),
      currency = j.str('currency'),
      network = j.str('network'),
      expiresAt = j.str('expires_at');

  final String address, amount, currency, network, expiresAt;
}

class PaymentProviderIntent {
  PaymentProviderIntent.fromJson(Json j)
    : id = j.str('id'),
      displayName = j.str('display_name'),
      checkoutUrl = j.str('checkout_url'),
      fields = {for (final e in (j['fields'] as Json? ?? {}).entries) e.key: '${e.value}'},
      orderId = j.str('order_id'),
      crypto = j.obj('crypto', CryptoPayment.fromJson);

  final String id, displayName, checkoutUrl, orderId;
  final Map<String, String> fields;
  final CryptoPayment? crypto;
}

/// Mirrors handler.AdminPaymentOrder from GET /api/admin/payments.
class AdminPaymentOrder {
  AdminPaymentOrder.fromJson(Json j)
    : id = j.str('id'),
      userId = j.str('user_id'),
      provider = j.str('provider'),
      orderType = j.str('order_type'),
      planTier = j.strN('plan_tier'),
      amountGb = j.dblN('amount_gb'),
      amount = j.dbl('amount'),
      currency = j.str('currency'),
      status = j.str('status'),
      createdAt = j.str('created_at'),
      paidAt = j.strN('paid_at');

  final String id, userId, provider, orderType, currency, status, createdAt;
  final String? planTier, paidAt;
  final double? amountGb;
  final double amount;
}

class Invoice {
  Invoice.fromJson(Json j)
    : id = j.str('id'),
      date = j.strN('date'),
      type = j.str('type'),
      description = j.str('description'),
      amount = j.dbl('amount'),
      currency = j.str('currency'),
      status = j.str('status');

  final String id, type, description, currency, status;
  final String? date;
  final double amount;
}
