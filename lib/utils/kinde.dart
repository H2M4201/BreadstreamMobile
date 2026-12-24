import 'dart:async';
import 'dart:convert';

import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'config.dart';

/// Kinde session: authorization code + PKCE through the system browser, with
/// tokens in the platform keystore. Same client id and scopes as the web app.
class KindeClient {
  KindeClient({
    required this.domain,
    required this.clientId,
    this.appAuth = const FlutterAppAuth(),
    this.storage = const FlutterSecureStorage(),
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  static const _storageKey = 'breadstream.kinde';
  static const _scopes = ['openid', 'profile', 'email', 'offline'];

  /// Refresh this long before expiry so a request never carries a token that
  /// dies in flight.
  static const _expirySkew = Duration(seconds: 30);

  final String domain;
  final String clientId;
  final FlutterAppAuth appAuth;
  final FlutterSecureStorage storage;
  final http.Client _http;

  String? _accessToken, _refreshToken, _idToken;
  DateTime? _expiresAt;
  Future<String?>? _refreshing;

  /// Latched from the moment sign-out starts until it finishes. Starting a
  /// login in that window would find the identity provider's session cookie
  /// still alive and sign the user straight back in.
  bool _signingOut = false;

  AuthorizationServiceConfiguration get _service => AuthorizationServiceConfiguration(
    authorizationEndpoint: '$domain/oauth2/auth',
    tokenEndpoint: '$domain/oauth2/token',
    endSessionEndpoint: '$domain/logout',
  );

  /// Loads the stored session. Call once before anything else.
  Future<void> restore() async {
    final raw = await storage.read(key: _storageKey);
    if (raw == null) return;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    _accessToken = j['access'] as String?;
    _refreshToken = j['refresh'] as String?;
    _idToken = j['id'] as String?;
    _expiresAt = DateTime.tryParse(j['expires'] as String? ?? '');
  }

  bool get isAuthenticated => _accessToken != null;

  Future<void> _store(TokenResponse r) async {
    _accessToken = r.accessToken;
    // Kinde rotates refresh tokens; keep the old one only if none came back.
    _refreshToken = r.refreshToken ?? _refreshToken;
    _idToken = r.idToken ?? _idToken;
    _expiresAt = r.accessTokenExpirationDateTime;
    await storage.write(
      key: _storageKey,
      value: jsonEncode({
        'access': _accessToken,
        'refresh': _refreshToken,
        'id': _idToken,
        'expires': _expiresAt?.toIso8601String(),
      }),
    );
  }

  Future<void> _clear() async {
    _accessToken = _refreshToken = _idToken = null;
    _expiresAt = null;
    await storage.delete(key: _storageKey);
  }

  Future<void> _authorize({List<String>? prompt, String? loginHint}) async {
    if (_signingOut) return;
    await _store(
      await appAuth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          clientId,
          authRedirectUrl,
          serviceConfiguration: _service,
          scopes: _scopes,
          promptValues: prompt,
          loginHint: loginHint,
        ),
      ),
    );
  }

  Future<void> signIn() => _authorize();

  Future<void> register() => _authorize(prompt: ['create']);

  /// Kinde's sign-in step for this user (prompt=login).
  Future<void> startPasswordChange(String email) =>
      _authorize(prompt: ['login'], loginHint: email.isEmpty ? null : email);

  /// Ends the browser session at Kinde, then forgets the tokens. The tokens are
  /// dropped even when the browser step is dismissed or fails.
  Future<void> signOut() async {
    _signingOut = true;
    final idToken = _idToken;
    try {
      await appAuth.endSession(
        EndSessionRequest(
          idTokenHint: idToken,
          postLogoutRedirectUrl: authLogoutRedirectUrl,
          serviceConfiguration: _service,
          additionalParameters: {'redirect': authLogoutRedirectUrl},
        ),
      );
    } finally {
      await _clear();
      _signingOut = false;
    }
  }

  /// Returns a usable access token, refreshing it when it is about to expire.
  /// Null means signed out; a transient refresh failure throws, so callers can
  /// retry instead of treating the user as logged out.
  Future<String?> getAccessToken() async {
    if (_accessToken == null) return null;
    final expires = _expiresAt;
    if (expires == null || expires.isAfter(DateTime.now().add(_expirySkew))) return _accessToken;
    // Refresh tokens are single-use: concurrent callers share one refresh.
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<String?> _refresh() async {
    if (_refreshToken == null) {
      await _clear();
      return null;
    }
    try {
      await _store(
        await appAuth.token(
          TokenRequest(
            clientId,
            authRedirectUrl,
            serviceConfiguration: _service,
            refreshToken: _refreshToken,
            scopes: _scopes,
          ),
        ),
      );
      return _accessToken;
    } on FlutterAppAuthPlatformException catch (e) {
      if (e.platformErrorDetails.error != 'invalid_grant') rethrow;
      await _clear();
      return null;
    }
  }

  /// Opens Kinde's hosted account portal (profile, MFA; not password).
  Future<void> openAccountPortal() async {
    if (_signingOut) return;
    final token = await getAccessToken();
    if (token == null) throw StateError('No signed-in session');
    final res = await _http.get(
      Uri.parse('$domain/account_api/v1/portal_link?return_url=${Uri.encodeComponent(apiOrigin)}'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) throw StateError('portal_link failed: ${res.statusCode}');
    final url = (jsonDecode(res.body) as Map<String, dynamic>)['url'] as String?;
    if (url == null || url.isEmpty) throw StateError('portal_link returned no url');
    if (!await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView)) throw StateError('portal did not open');
  }
}
