import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'appearance.dart';
import 'contexts/auth.dart';
import 'contexts/notify.dart';
import 'i18n.dart';
import 'router.dart';
import 'theme.dart';
import 'utils/api.dart';
import 'utils/breadstream.dart';
import 'utils/config.dart';
import 'utils/json.dart';
import 'utils/kinde.dart';

typedef KindeBuilder = KindeClient Function(String domain, String clientId);

/// Fetches the public config, restores the session, then runs the routed app.
class BreadstreamApp extends StatefulWidget {
  const BreadstreamApp({
    super.key,
    required this.prefs,
    this.client,
    this.origin = apiOrigin,
    this.createKinde,
    this.initialLocation = '/',
  });

  final SharedPreferences prefs;

  /// Test seams.
  final http.Client? client;
  final String origin, initialLocation;
  final KindeBuilder? createKinde;

  @override
  State<BreadstreamApp> createState() => _BreadstreamAppState();
}

class _BreadstreamAppState extends State<BreadstreamApp> {
  final _notify = Notify();
  late final _client = widget.client ?? http.Client();
  late final _appearance = Appearance(widget.prefs);
  late final GoRouter _router = createRouter(initialLocation: widget.initialLocation);
  Auth? _auth;
  BreadstreamService? _service;
  bool _configError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_boot());
  }

  @override
  void dispose() {
    _router.dispose();
    _auth?.dispose();
    _appearance.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      final config = await API(
        getAccessToken: () async => null,
        client: _client,
        origin: widget.origin,
      ).get('/public-config') as Json;
      final (domain, clientId) = (config.str('kindeDomain'), config.str('kindeClientId'));
      final kinde =
          widget.createKinde?.call(domain, clientId) ??
          KindeClient(domain: domain, clientId: clientId, httpClient: _client);
      try {
        await kinde.restore();
      } catch (e) {
        // An unreadable keystore means signing in again, not a dead app.
        debugPrint('session restore: $e');
      }
      if (!mounted) return;
      final api = API(getAccessToken: kinde.getAccessToken, client: _client, origin: widget.origin);
      setState(() {
        _service = BreadstreamService(api);
        _auth = Auth(kinde: kinde, api: api);
      });
    } catch (_) {
      if (mounted) setState(() => _configError = true);
    }
  }

  void _retry() {
    setState(() => _configError = false);
    unawaited(_boot());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _appearance,
    builder: (context, _) {
      final theme = _appearance.dark ? darkTheme : lightTheme;
      final auth = _auth;
      if (auth == null) {
        return MaterialApp(
          theme: theme,
          debugShowCheckedModeBanner: false,
          home: _configError
              ? ErrorScreen(message: t('Failed to load configuration. Please retry.'), onRetry: _retry)
              : const LoadingScreen(),
        );
      }
      return MultiProvider(
        providers: [
          Provider<BreadstreamService>.value(value: _service!),
          Provider<Notify>.value(value: _notify),
          ChangeNotifierProvider<Auth>.value(value: auth),
          ChangeNotifierProvider<Appearance>.value(value: _appearance),
        ],
        child: MaterialApp.router(
          title: 'BreadStream',
          theme: theme,
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _notify.messengerKey,
          locale: Locale(i18n.locale),
          supportedLocales: const [Locale('en'), Locale('vi')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: _router,
        ),
      );
    },
  );
}
