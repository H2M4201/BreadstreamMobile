import 'dart:async';
import 'dart:collection';

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

enum Severity { info, success, warning, error }

/// Queued notifications: rapid successive notify() calls do not replace each
/// other; each message is shown in FIFO order.
class Notify {
  final messengerKey = GlobalKey<ScaffoldMessengerState>();
  final _queue = Queue<(String, Severity)>();
  bool _showing = false;

  void call(String message, [Severity severity = Severity.info]) {
    _queue.add((message, severity));
    if (!_showing) unawaited(_drain());
  }

  void success(String message) => call(message, Severity.success);
  void error(String message) => call(message, Severity.error);

  Future<void> _drain() async {
    _showing = true;
    try {
      while (_queue.isNotEmpty) {
        final (message, severity) = _queue.removeFirst();
        final messenger = messengerKey.currentState;
        if (messenger == null) continue;
        final color = switch (severity) {
          Severity.info => const Color(0xFF0369A1),
          Severity.success => const Color(0xFF15803D),
          Severity.warning => const Color(0xFFB45309),
          Severity.error => darkScheme.danger,
        };
        await messenger
            .showSnackBar(
              SnackBar(
                content: Text(message, style: const TextStyle(color: Colors.white)),
                backgroundColor: color,
                duration: const Duration(seconds: 5),
                showCloseIcon: true,
                closeIconColor: Colors.white,
              ),
            )
            .closed;
      }
    } finally {
      _showing = false;
    }
  }
}
