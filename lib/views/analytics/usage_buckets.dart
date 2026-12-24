import '../../types/session.dart';
import '../../utils/format.dart';

class UsageBucket {
  UsageBucket(this.label, this.start, this.end);

  final String label;
  final DateTime start, end;
  double bytesIn = 0, bytesOut = 0;
}

String _pad(int n) => '$n'.padLeft(2, '0');

/// Hourly buckets for one day, daily ones otherwise. Each session's bytes are
/// spread over the buckets it overlaps, in proportion to the time in each.
List<UsageBucket> buildUsageBuckets(List<StreamSession> sessions, int days, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final buckets = days == 1 ? _hourly(at) : _daily(at, days);
  _distribute(buckets, sessions);
  return buckets;
}

List<UsageBucket> _hourly(DateTime now) => [
  for (var i = 23; i >= 0; i--)
    () {
      final start = DateTime(now.year, now.month, now.day, now.hour).subtract(Duration(hours: i));
      return UsageBucket('${_pad(start.hour)}:00', start, start.add(const Duration(hours: 1)));
    }(),
];

List<UsageBucket> _daily(DateTime now, int days) => [
  // Calendar arithmetic, so a daylight-saving change never skips a day.
  for (var i = days; i >= 0; i--)
    () {
      final start = DateTime(now.year, now.month, now.day - i);
      return UsageBucket(
        '${_pad(start.month)}-${_pad(start.day)}',
        start,
        DateTime(start.year, start.month, start.day + 1),
      );
    }(),
];

void _distribute(List<UsageBucket> buckets, List<StreamSession> sessions) {
  for (final s in sessions) {
    final start = parseDate(s.startedAt), end = parseDate(s.endedAt);
    if (start == null || end == null) continue;
    final duration = end.difference(start).inMilliseconds;
    if (duration <= 0) {
      final bucket = buckets.where((b) => !start.isBefore(b.start) && start.isBefore(b.end)).firstOrNull;
      bucket?.bytesIn += s.ingressBytes;
      bucket?.bytesOut += s.egressBytes;
      continue;
    }
    for (final b in buckets) {
      final from = start.isAfter(b.start) ? start : b.start;
      final to = end.isBefore(b.end) ? end : b.end;
      final overlap = to.difference(from).inMilliseconds;
      if (overlap <= 0) continue;
      b.bytesIn += s.ingressBytes * overlap / duration;
      b.bytesOut += s.egressBytes * overlap / duration;
    }
  }
}
