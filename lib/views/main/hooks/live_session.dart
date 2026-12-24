import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../types/session.dart';
import '../../../utils/breadstream.dart';
import '../../../utils/json.dart';
import '../../../utils/sse.dart';

typedef ToastHandler = void Function(String event, Json data);

/// Single source of truth for the project's live session. SSE events are bare
/// "refetch" signals: the snapshot from the API is always the truth, so no field
/// can be silently dropped, and a refetch on every (re)connect closes the SSE
/// reconnect gap.
class LiveSessionController extends ChangeNotifier {
  LiveSessionController({
    required this.projectId,
    required this.breadstream,
    required this.onToast,
    required this.onPrimarySwitch,
    required this.onDestinationsChanged,
  });

  final String projectId;
  final BreadstreamService breadstream;
  final ToastHandler onToast;
  final void Function(String newHlsUrl) onPrimarySwitch;
  final VoidCallback onDestinationsChanged;

  ActiveSession? session;
  Object? error;

  /// Counts successful snapshots, so optimistic UI can tell when it is stale.
  int snapshotVersion = 0;

  /// Data plane of the connected primary ingress, or null while there is none.
  String? get livePrimaryServerId {
    final p = session?.primary;
    return p != null && p.connected ? p.dataPlaneId : null;
  }

  SseConnection? _sse;
  bool _inFlight = false;
  bool _disposed = false;
  Completer<void>? _queued;

  /// Takes the first snapshot and opens the event stream.
  void start() {
    unawaited(refetch());
    final api = breadstream.api;
    _sse = SseConnection(
      client: api.client,
      uri: api.uri('/projects/$projectId/events'),
      getAccessToken: api.getAccessToken,
      onOpen: () {
        // Every (re)connect re-snapshots: covers events missed while disconnected.
        unawaited(refetch());
        onDestinationsChanged();
      },
      onEvent: (e) => handleEvent(e.event, e.data),
    );
  }

  /// The OS may have dropped the socket silently while the app was suspended.
  void onAppResumed() {
    unawaited(refetch());
    _sse?.reconnect();
  }

  /// Overlapping calls coalesce: at most one fetch in flight, at most one queued.
  Future<void> refetch() async {
    if (_disposed) return;
    if (_inFlight) return (_queued ??= Completer<void>()).future;
    _inFlight = true;
    try {
      final snap = await breadstream.getActiveSession(projectId);
      if (_disposed) return;
      session = snap;
      error = null;
      snapshotVersion++;
    } catch (e) {
      // Keep the last-known session on error rather than blanking the UI.
      error = e;
    } finally {
      _inFlight = false;
      final queued = _queued;
      _queued = null;
      if (!_disposed) notifyListeners();
      if (queued != null) {
        await refetch();
        queued.complete();
      }
    }
  }

  @visibleForTesting
  void handleEvent(String event, String raw) {
    if (_disposed) return;
    final data = _parse(raw);
    switch (event) {
      // Primary and backup are separate ingest sessions on one stream, and each
      // emits its own started/ended. The stream went live only when the first
      // one connects, and ended only when none is left.
      case 'session.started':
        final wasLive = session != null;
        unawaited(refetch());
        if (!wasLive) onToast(event, data);
      case 'session.ended':
        unawaited(
          refetch().then((_) {
            if (!_disposed && session == null) onToast(event, data);
          }),
        );
      case 'session.metrics':
        unawaited(refetch());
      case 'destination.failed' || 'quota.warning':
        onToast(event, data);
      // Another member (or device) changed the destination list.
      case 'destinations.changed':
        onDestinationsChanged();
      case 'session.primary_switched':
        final url = data['new_hls_url'];
        if (url is String && url.isNotEmpty) onPrimarySwitch(url);
        // Repoints the live-primary server, and the pull links that follow it.
        unawaited(refetch());
        onToast(event, data);
    }
  }

  static Json _parse(String raw) {
    try {
      final v = jsonDecode(raw);
      return v is Json ? v : {};
    } on FormatException {
      return {};
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _sse?.close();
    super.dispose();
  }
}
