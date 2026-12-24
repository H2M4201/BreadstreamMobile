import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class SseEvent {
  const SseEvent(this.event, this.data);

  final String event;
  final String data;
}

/// Splits a text/event-stream body into events. [onRetry] receives the
/// server-suggested reconnect delay.
Stream<SseEvent> parseSse(Stream<List<int>> body, {void Function(Duration)? onRetry}) async* {
  var event = '';
  final data = <String>[];
  await for (final line in body.transform(utf8.decoder).transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (data.isNotEmpty) yield SseEvent(event.isEmpty ? 'message' : event, data.join('\n'));
      event = '';
      data.clear();
      continue;
    }
    if (line.startsWith(':')) continue;
    final colon = line.indexOf(':');
    final field = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);
    switch (field) {
      case 'event':
        event = value;
      case 'data':
        data.add(value);
      case 'retry':
        final ms = int.tryParse(value);
        if (ms != null) onRetry?.call(Duration(milliseconds: ms));
    }
  }
}

/// Reconnecting SSE subscription. 403/404 stop it for good; any other failure
/// (401, 5xx, network, server close) retries, and because the token is fetched
/// on every connect an expired-token 401 heals itself.
class SseConnection {
  SseConnection({
    required this.client,
    required this.uri,
    required this.getAccessToken,
    required this.onOpen,
    required this.onEvent,
    this.retryDelay = const Duration(seconds: 1),
  }) {
    unawaited(_run());
  }

  final http.Client client;
  final Uri uri;
  final Future<String?> Function() getAccessToken;
  final void Function() onOpen;
  final void Function(SseEvent) onEvent;
  Duration retryDelay;

  bool _closed = false;
  bool _skipDelay = false;
  StreamSubscription<SseEvent>? _sub;
  Completer<void>? _ended;
  Completer<void>? _wake;

  Future<void> _run() async {
    while (!_closed) {
      try {
        if (!await _connectOnce()) return;
      } catch (_) {
        // Retried below.
      }
      if (_closed) return;
      if (_skipDelay) {
        _skipDelay = false;
        continue;
      }
      final wake = _wake = Completer<void>();
      await Future.any([wake.future, Future<void>.delayed(retryDelay)]);
      _wake = null;
    }
  }

  /// Returns false when the failure is fatal and retrying is pointless.
  Future<bool> _connectOnce() async {
    final token = await getAccessToken();
    if (_closed) return false;
    final req = http.Request('GET', uri)..headers['Accept'] = 'text/event-stream';
    if (token != null) req.headers['Authorization'] = 'Bearer $token';
    final res = await client.send(req);
    final isStream = (res.headers['content-type'] ?? '').contains('text/event-stream');
    if (_closed || res.statusCode != 200 || !isStream) {
      unawaited(res.stream.listen(null).cancel());
      return !_closed && res.statusCode != 403 && res.statusCode != 404;
    }
    onOpen();
    final ended = _ended = Completer<void>();
    _sub = parseSse(res.stream, onRetry: (d) => retryDelay = d).listen(
      onEvent,
      onError: (_) => _finish(ended),
      onDone: () => _finish(ended),
      cancelOnError: true,
    );
    await ended.future;
    return true;
  }

  void _finish(Completer<void> c) {
    if (!c.isCompleted) c.complete();
  }

  /// Drops the current connection and dials again at once. Used when the app
  /// returns to the foreground: the OS may have killed the socket silently.
  void reconnect() {
    final ended = _ended;
    if (ended != null && !ended.isCompleted) {
      _skipDelay = true;
      unawaited(_sub?.cancel());
      ended.complete();
    } else {
      final wake = _wake;
      if (wake != null) _finish(wake);
    }
  }

  void close() {
    _closed = true;
    unawaited(_sub?.cancel());
    final ended = _ended;
    if (ended != null) _finish(ended);
    final wake = _wake;
    if (wake != null) _finish(wake);
  }
}
