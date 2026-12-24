import 'dart:convert';

import 'package:breadstream_mobile/misc/hls_player.dart';
import 'package:breadstream_mobile/types/admin.dart';
import 'package:breadstream_mobile/types/media.dart';
import 'package:breadstream_mobile/types/session.dart';
import 'package:breadstream_mobile/types/billing.dart';
import 'package:breadstream_mobile/contexts/auth.dart';
import 'package:breadstream_mobile/utils/api.dart';
import 'package:breadstream_mobile/utils/format_bytes.dart';
import 'package:breadstream_mobile/utils/plan.dart';
import 'package:breadstream_mobile/utils/sse.dart';
import 'package:breadstream_mobile/views/admin/users.dart';
import 'package:breadstream_mobile/views/analytics/usage_buckets.dart';
import 'package:breadstream_mobile/views/billing/checkout_page.dart';
import 'package:breadstream_mobile/views/billing/pricing.dart';
import 'package:breadstream_mobile/views/destinations/destination_form.dart';
import 'package:breadstream_mobile/views/destinations/services/services.dart';
import 'package:breadstream_mobile/views/invite/invite_claim_view.dart';
import 'package:breadstream_mobile/views/main/components/live_source_panel.dart';
import 'package:breadstream_mobile/views/main/components/pull_links_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/fake_backend.dart';

void main() {
  test('formatBytes uses decimal units and never drops a unit at exact powers', () {
    expect(formatBytes(0), '0 B');
    expect(formatBytes(999), '999 B');
    expect(formatBytes(1000), '1.0 KB');
    expect(formatBytes(1e6), '1.0 MB');
    expect(formatBytes(1e9), '1.00 GB');
    expect(formatBytes(1e18), '1000000.00 TB');
  });

  test('SRT is limited to the tiers that include it', () {
    expect(planSupportsSRT('free'), isFalse);
    expect(planSupportsSRT(null), isFalse);
    expect(planSupportsSRT('Pro'), isTrue);
  });

  group('SSE', () {
    test('parses events split across chunks, comments, retry and multi-line data', () async {
      final retries = <Duration>[];
      final chunks = [': hi\nretry: 50\nevent: a', '\ndata: {"x"', ':1}\n\nda', 'ta: l1\ndata: l2\n\n'];
      final events = await parseSse(Stream.fromIterable(chunks.map(utf8.encode)), onRetry: retries.add).toList();
      expect([for (final e in events) (e.event, e.data)], [('a', '{"x":1}'), ('message', 'l1\nl2')]);
      expect(retries, [const Duration(milliseconds: 50)]);
    });

    Future<int> attempts(int status) async {
      var n = 0;
      final sse = SseConnection(
        client: MockClient((_) async {
          n++;
          return http.Response('', status);
        }),
        uri: Uri.parse('https://x.test/events'),
        getAccessToken: () async => 't$n',
        onOpen: () {},
        onEvent: (_) {},
        retryDelay: const Duration(milliseconds: 5),
      );
      await Future<void>.delayed(const Duration(milliseconds: 60));
      sse.close();
      return n;
    }

    test('403 and 404 stop for good', () async {
      expect(await attempts(403), 1);
      expect(await attempts(404), 1);
    });
    test('401 and 5xx keep retrying', () async {
      expect(await attempts(401), greaterThan(1));
      expect(await attempts(503), greaterThan(1));
    });
  });

  group('API', () {
    test('sends the token and body, and surfaces the server error', () async {
      final backend = FakeBackend({
        'POST /ok': (b) => b,
        'POST /bad': (_) => const Failure(402, 'limit reached'),
        'DELETE /gone': (_) => null,
      });
      final api = API(getAccessToken: () async => 'abc', client: backend.client, origin: 'https://x.test');
      expect(await api.post('/ok', {'a': 1}), {'a': 1});
      expect(backend.calls.single.auth, 'Bearer abc');
      expect(await api.delete('/gone'), isNull);
      await expectLater(
        api.post('/bad'),
        throwsA(isA<ApiException>().having((e) => (e.status, e.message), 'error', (402, 'limit reached'))),
      );
    });
  });

  group('Auth', () {
    Auth auth(FakeKinde kinde, Object? Function(Object?) me) => Auth(
      kinde: kinde,
      api: API(
        getAccessToken: kinde.getAccessToken,
        client: FakeBackend({'GET /auth/me': me}).client,
        origin: 'https://x.test',
      ),
      retryDelay: const Duration(milliseconds: 1),
    );

    test('a transient profile failure is retried, not treated as signed out', () async {
      var n = 0;
      final a = auth(FakeKinde(), (_) => ++n < 3 ? const Failure(503, 'x') : {'id': 'u', 'platform_role': 'admin'});
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(a.profile?.id, 'u');
      expect(a.profileError, isFalse);
      expect(a.hasRole(PlatformRole.moderator), isTrue);
      expect(a.hasRole(PlatformRole.superAdmin), isFalse);
    });

    test('gives up after three retries; a 401 is signed out at once', () async {
      var n = 0;
      final failing = auth(FakeKinde(), (_) {
        n++;
        return const Failure(500, 'x');
      });
      final rejected = auth(FakeKinde(), (_) => const Failure(401, 'x'));
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect((n, failing.profileError), (4, true));
      expect((rejected.profile, rejected.profileError, rejected.loading), (null, false, false));
    });
  });

  group('links', () {
    final dp = DataPlane.fromJson({
      'public_rtmp_url': 'rtmp://live.test:1935/live',
      'public_srt_url': 'srt://live.test:6000?mode=caller',
    });
    test('pull links', () {
      expect(pullLink(dp, 'rtmp', 'K'), 'rtmp://live.test:1935/play/K');
      expect(pullLink(dp, 'srt', 'K'), 'srt://live.test:6000?mode=caller&streamid=read:K');
      expect(pullLink(dp, 'rtmps', 'K'), '');
      expect(pullLink(null, 'rtmp', 'K'), '');
      expect(rtmpVideoBlocked('hevc'), isTrue);
      expect(rtmpVideoBlocked('h264'), isFalse);
      expect(rtmpVideoBlocked(null), isFalse);
    });
    test('ingest key carries the SRT stream id', () {
      expect(ingestKey('live_1', 'srt'), '#!::r=live_1,m=publish');
      expect(ingestKey('live_1', 'rtmp'), 'live_1');
    });
    test('invite token and payment result', () {
      expect(inviteTokenFrom('see https://a.b/#/invite/tok%2B1 ok'), 'tok+1');
      expect(inviteTokenFrom('https://a.b/#/projects'), isNull);
      expect(paymentStatusOf('https://a.b/#/billing?payment_status=success&order_id=1'), 'success');
      expect(paymentStatusOf('https://a.b/#/billing'), '');
      expect(paymentStatusOf('https://pay.test/checkout'), isNull);
    });
  });

  group('destinations', () {
    ServiceDef byProtocol(String p) => services.firstWhere((s) => s.protocol == p);

    test('SRT needs a port and HLS needs https', () {
      expect(validateService(byProtocol('srt'), ServiceSettings(url: 'srt://a.test')), isNotNull);
      expect(validateService(byProtocol('srt'), ServiceSettings(url: 'srt://a.test:6000')), isNull);
      expect(validateService(byProtocol('hls'), ServiceSettings(url: 'http://a.test')), isNotNull);
    });
    test('protocol-specific fields are only sent for their protocol', () {
      final rtmp = buildServiceRequest(byProtocol('rtmp'), '', ServiceSettings(url: 'rtmp://a', streamKey: 'k'));
      expect(rtmp.toJson().keys, isNot(anyElement(startsWith('srt'))));
      expect(rtmp.name, byProtocol('rtmp').name);
      final srt = buildServiceRequest(byProtocol('srt'), 'x', ServiceSettings(url: 'srt://a:1')).toJson();
      expect(srt['srtLatencyMs'], 200);
      expect(srt.containsKey('srtPassphrase'), isFalse);
    });
    test('plan limit has its own copy', () {
      expect(destinationSaveErrorMessage(ApiException('x', 402)), contains('destination limit'));
      expect(destinationSaveErrorMessage(ApiException('link_loop', 400)), contains('loop'));
    });
  });

  test('playback failures map to regrant, viewer limit or retry', () async {
    Future<PlaybackFailure> on(int status) =>
        classifyFailure(MockClient((_) async => http.Response('', status)), Uri.parse('https://x.test/a.m3u8'));
    expect(await on(403), PlaybackFailure.regrant);
    expect(await on(429), PlaybackFailure.tooManyViewers);
    expect(await on(500), PlaybackFailure.retry);
  });

  group('billing', () {
    ({String label, bool disabled}) state(Period p, String tier, {double? price = 5, bool canPay = true}) =>
        buyState(p, tier, 'standard', price, canPay: canPay, currency: 'USD');

    test('monthly tiers at or below the plan in force are not for sale', () {
      expect(state(Period.month, 'standard'), (label: 'Current plan', disabled: true));
      expect(state(Period.month, 'starter'), (label: 'Included', disabled: true));
      expect(state(Period.month, 'pro'), (label: 'Buy', disabled: false));
      expect(state(Period.day, 'starter'), (label: 'Buy', disabled: false));
      expect(state(Period.day, 'starter', price: null), (label: 'Not available in USD', disabled: true));
      expect(state(Period.day, 'starter', price: null, canPay: false), (label: 'Buy', disabled: true));
    });
    test('the first matching volume discount applies', () {
      final discounts = [
        VolumeDiscount.fromJson({'min_gb': 1000, 'discount_pct': 0.2}),
        VolumeDiscount.fromJson({'min_gb': 500, 'discount_pct': 0.1}),
      ];
      expect(calculateEffectivePrice(2, 100, discounts), 200);
      expect(calculateEffectivePrice(2, 500, discounts), 900);
      expect(calculateEffectivePrice(2, 1000, discounts), 1600);
    });
  });

  test('usage is spread over the hours a session overlaps', () {
    final now = DateTime(2026, 5, 10, 12, 30);
    final s = StreamSession.fromJson({
      'started_at': DateTime(2026, 5, 10, 10, 30).toUtc().toIso8601String(),
      'ended_at': DateTime(2026, 5, 10, 11, 30).toUtc().toIso8601String(),
      'ingress_bytes': 1000,
      'egress_bytes': 400,
    });
    final b = buildUsageBuckets([s], 1, now: now);
    expect(b.length, 24);
    expect(
      {for (final x in b.where((x) => x.bytesIn > 0)) x.label: (x.bytesIn, x.bytesOut)},
      {'10:00': (500, 200), '11:00': (500, 200)},
    );
    expect(buildUsageBuckets([s], 7, now: now).last.bytesIn, 1000);
  });

  test('assignable platform roles', () {
    expect(assignableRoles(PlatformRole.superAdmin, PlatformRole.superAdmin), PlatformRole.values);
    expect(assignableRoles(PlatformRole.admin, PlatformRole.user), [PlatformRole.user, PlatformRole.moderator]);
    expect(assignableRoles(PlatformRole.admin, PlatformRole.admin), isEmpty);
    expect(assignableRoles(PlatformRole.moderator, PlatformRole.user), isEmpty);
  });
}
