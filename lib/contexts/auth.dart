import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';

import '../utils/api.dart';
import '../utils/auth.dart';
import '../utils/kinde.dart';

enum PlatformRole {
  user('user'),
  moderator('moderator'),
  admin('admin'),
  superAdmin('super_admin');

  const PlatformRole(this.id);

  final String id;

  static PlatformRole? parse(String? value) {
    for (final r in values) {
      if (r.id == value) return r;
    }
    return null;
  }
}

bool roleAtLeast(PlatformRole? role, PlatformRole min) => role != null && role.index >= min.index;

/// The user closed the browser sheet: not a failure worth reporting.
bool isSignInCancelled(Object e) => e is FlutterAppAuthUserCancelledException;

class Auth extends ChangeNotifier {
  Auth({required this.kinde, required this.api, this.retryDelay = const Duration(seconds: 1)}) {
    unawaited(_loadProfile());
  }

  static const _maxRetries = 3;

  final KindeClient kinde;
  final API api;
  final Duration retryDelay;

  UserInfo? profile;
  bool loading = true;
  bool profileError = false;

  bool _autoSignIn = true;

  /// True once per app run: the sign-in screen opens the browser by itself on a
  /// cold start, then waits for a tap so signing out or cancelling never
  /// bounces the user straight back into it.
  bool takeAutoSignIn() {
    final auto = _autoSignIn;
    _autoSignIn = false;
    return auto;
  }

  int _attempt = 0;
  bool _disposed = false;

  PlatformRole? get role => PlatformRole.parse(profile?.platformRole);
  bool hasRole(PlatformRole min) => roleAtLeast(role, min);

  // getUser() returns null only when genuinely unauthenticated; transient
  // failures throw and are retried with backoff so a blip never bounces a
  // signed-in user back to the login redirect.
  Future<void> _loadProfile() async {
    final attempt = ++_attempt;
    profile = null;
    profileError = false;
    loading = kinde.isAuthenticated;
    _notify();
    if (!loading) return;
    for (var retry = 0; ; retry++) {
      try {
        final p = await getUser(api);
        if (attempt != _attempt) return;
        profile = p;
        break;
      } catch (_) {
        if (attempt != _attempt) return;
        if (retry == _maxRetries) {
          profileError = true;
          break;
        }
        await Future<void>.delayed(retryDelay * (1 << retry));
        if (attempt != _attempt) return;
      }
    }
    loading = false;
    _notify();
  }

  void retryProfile() => unawaited(_loadProfile());

  Future<void> signIn() async {
    await kinde.signIn();
    await _loadProfile();
  }

  Future<void> register() async {
    await kinde.register();
    await _loadProfile();
  }

  Future<void> signOut() async {
    try {
      await kinde.signOut();
    } catch (e) {
      // The local session is gone either way; only the browser step failed.
      debugPrint('sign-out: $e');
    }
    _autoSignIn = false;
    await _loadProfile();
  }

  Future<void> openAccountPortal() => kinde.openAccountPortal();

  Future<void> startPasswordChange() async {
    await kinde.startPasswordChange(profile?.email ?? '');
    await _loadProfile();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _attempt++;
    super.dispose();
  }
}
