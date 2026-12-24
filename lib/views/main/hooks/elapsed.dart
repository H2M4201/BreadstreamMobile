import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../utils/format.dart';

/// Formats elapsed seconds into MM:SS.
String formatElapsed(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  return '${'${s ~/ 60}'.padLeft(2, '0')}:${'${s % 60}'.padLeft(2, '0')}';
}

/// m:ss for the delay/holding/remaining stats.
String formatSpan(num seconds) {
  final s = seconds < 0 ? 0 : seconds.round();
  return '${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')}';
}

/// Rebuilds every second with the time since [startedAt], measured from that
/// timestamp so it reflects the real session duration. 00:00 without one.
class Elapsed extends StatefulWidget {
  const Elapsed({super.key, required this.startedAt, required this.builder});

  final String? startedAt;
  final Widget Function(BuildContext context, String elapsed) builder;

  @override
  State<Elapsed> createState() => _ElapsedState();
}

class _ElapsedState extends State<Elapsed> {
  late final _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer.isActive;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = parseDate(widget.startedAt);
    return widget.builder(context, formatElapsed(start == null ? 0 : DateTime.now().difference(start).inSeconds));
  }
}
