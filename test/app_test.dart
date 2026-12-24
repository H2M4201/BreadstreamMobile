import 'package:breadstream_mobile/app.dart';
import 'package:breadstream_mobile/i18n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_backend.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;

  // Outside the widget tests: large assets decode in an isolate, which never
  // completes under their fake clock.
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    await initializeDateFormatting();
    await i18n.load(prefs);
    i18n.activate('en');
  });

  Map<String, Object? Function(Object?)> routes(String role) => {
    'GET /public-config': (_) => {'kindeDomain': 'https://auth.test', 'kindeClientId': 'c'},
    'GET /auth/me': (_) => {'id': 'me', 'email': 'me@example.com', 'plan': 'free', 'platform_role': role},
    'GET /projects': (_) => [
      {'id': 'p1', 'name': 'Morning show', 'status': 'offline', 'role': 'owner', 'createdAt': '2026-05-01T00:00:00Z'},
    ],
    'GET /my-invitations': (_) => <Object?>[],
    'GET /admin/plans': (_) => {
      'plans': [
        {'plan_tier': 'free', 'data_transfer_quota_gb': 50},
        {'plan_tier': 'pro', 'data_transfer_quota_gb': 500},
      ],
    },
    'GET /admin/users': (_) => {
      'users': [_target],
      'total': 1,
    },
    'GET /admin/users/u2': (_) => {'user': _target, 'passes': <Object?>[]},
    'PATCH /admin/users/u2/plan': (_) => null,
    'GET /invites/tok/preview': (_) => {'projectId': 'p1', 'projectName': 'Morning show', 'role': 'editor'},
  };

  Future<FakeBackend> start(WidgetTester tester, {String role = 'user', FakeKinde? kinde, String at = '/'}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final backend = FakeBackend(routes(role));
    await tester.pumpWidget(
      BreadstreamApp(
        prefs: prefs,
        client: backend.client,
        origin: 'https://x.test',
        createKinde: (_, _) => kinde ?? FakeKinde(),
        initialLocation: at,
      ),
    );
    await tester.pumpAndSettle();
    return backend;
  }

  testWidgets('a signed-out start signs in, then lists BreadStream projects', (tester) async {
    final kinde = FakeKinde(signedIn: false);
    final backend = await start(tester, kinde: kinde);
    expect(kinde.signIns, 1);
    expect(find.text('Morning show'), findsOneWidget);
    expect(backend.where('GET', '/projects?product=breadstream'), isNotEmpty);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('a shared web invite link opens the invitation', (tester) async {
    final backend = await start(tester, at: 'https://x.test/#/invite/tok');
    expect(backend.where('GET', '/invites/tok/preview'), hasLength(1));
    expect(find.textContaining('Morning show'), findsWidgets);
  });

  testWidgets('a moderator only sees Users', (tester) async {
    await start(tester, role: 'moderator');
    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();
    expect(find.text('Users'), findsOneWidget);
    expect(find.text('Dataplanes'), findsNothing);
    expect(find.text('Payments'), findsNothing);
  });

  testWidgets('an admin plan change needs a reason and sends it', (tester) async {
    final backend = await start(tester, role: 'admin');
    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Users'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('target@example.com'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Free (50 GB)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pro (500 GB)').last);
    await tester.pumpAndSettle();
    final update = find.widgetWithText(OutlinedButton, 'Update Plan');
    expect(tester.widget<OutlinedButton>(update).onPressed, isNull);

    await tester.enterText(find.widgetWithText(TextField, 'Reason (required, audited)'), 'support case');
    await tester.pumpAndSettle();
    await tester.tap(update);
    await tester.pumpAndSettle();
    expect(backend.where('PATCH', '/admin/users/u2/plan').single.body, {'plan': 'pro', 'reason': 'support case'});
  });
}

const _target = {
  'id': 'u2',
  'email': 'target@example.com',
  'display_name': 'Target',
  'plan': 'free',
  'platform_role': 'user',
  'is_active': true,
  'created_at': '2026-05-01T00:00:00Z',
};
