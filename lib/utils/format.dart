import 'package:intl/intl.dart';

import '../i18n.dart';

/// Date/number helpers standing in for toLocaleString() and friends.
String formatInt(num n) => NumberFormat.decimalPattern(i18n.locale).format(n);

DateTime? parseDate(String? iso) => iso == null || iso.isEmpty ? null : DateTime.tryParse(iso)?.toLocal();

String formatDate(String? iso, {String fallback = '—'}) {
  final d = parseDate(iso);
  return d == null ? fallback : DateFormat.yMd(i18n.locale).format(d);
}

String formatDateTime(String? iso, {String fallback = '—'}) {
  final d = parseDate(iso);
  return d == null ? fallback : DateFormat.yMd(i18n.locale).add_Hm().format(d);
}
