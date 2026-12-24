import 'package:breadstream_mobile/utils/api.dart';
import 'package:breadstream_mobile/utils/breadstream.dart';
import 'package:breadstream_mobile/views/main/hooks/live_session.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';

void main() {
  const live = {
    'id': 's1',
    'primary': {'connected': true, 'data_plane_id': 'dp1'},
  };
  Object? snapshot;
  late FakeBackend backend;
  late List<String> toasts, switches;
  late int destinationReloads;
  late LiveSessionController c;

  setUp(() {
    snapshot = null;
    toasts = [];
    switches = [];
    destinationReloads = 0;
    backend = FakeBackend({'GET /projects/p/sessions': (_) => snapshot});
    c = LiveSessionController(
      projectId: 'p',
      breadstream: BreadstreamService(
        API(getAccessToken: () async => 't', client: backend.client, origin: 'https://x.test'),
      ),
      onToast: (e, _) => toasts.add(e),
      onPrimarySwitch: switches.add,
      onDestinationsChanged: () => destinationReloads++,
    );
  });
  tearDown(() => c.dispose());

  Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

  test('overlapping refetches coalesce into one in flight and one queued', () async {
    await Future.wait([for (var i = 0; i < 5; i++) c.refetch()]);
    expect(backend.calls.length, 2);
  });

  test('a backup joining or leaving does not announce start or end', () async {
    snapshot = live;
    c.handleEvent('session.started', '{}');
    await settle();
    expect(c.livePrimaryServerId, 'dp1');
    c.handleEvent('session.started', '{}');
    c.handleEvent('session.ended', '{}');
    await settle();
    expect(toasts, ['session.started']);
    snapshot = null;
    c.handleEvent('session.ended', '{}');
    await settle();
    expect(toasts, ['session.started', 'session.ended']);
  });

  test('failover repoints playback; destination changes reload', () async {
    c.handleEvent('session.primary_switched', '{"new_hls_url":"https://b.test/x.m3u8"}');
    c.handleEvent('destinations.changed', 'not json');
    await settle();
    expect(switches, ['https://b.test/x.m3u8']);
    expect(destinationReloads, 1);
  });

  test('an error keeps the last known session', () async {
    snapshot = live;
    await c.refetch();
    snapshot = const Failure(500, 'x');
    await c.refetch();
    expect(c.session?.id, 's1');
    expect(c.error, isNotNull);
  });
}
