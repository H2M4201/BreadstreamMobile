import 'dart:math';

/// Formats a byte count using decimal (SI) units: 1 KB = 1000 B.
///
/// Decimal rather than binary is load-bearing: quotas are metered in decimal GB
/// and storage reports object sizes the same way, so a 1024 divisor would make
/// the UI disagree with the bill.
String formatBytes(num bytes, [List<String> units = const ['B', 'KB', 'MB', 'GB', 'TB']]) {
  if (!(bytes > 0)) return '0 ${units[0]}';
  const k = 1000;
  // Compare against the powers directly: log(1000)/log(1000^1) rounds down in
  // floating point and would print exact powers one unit too low.
  var i = 0;
  while (i < units.length - 1 && bytes >= pow(k, i + 1)) {
    i++;
  }
  if (i == 0) return '${bytes.round()} ${units[0]}';
  // GB and above carry a second decimal: quota figures are compared there.
  return '${(bytes / pow(k, i)).toStringAsFixed(i >= 3 ? 2 : 1)} ${units[i]}';
}
