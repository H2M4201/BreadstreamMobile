import 'dart:async';

import 'package:flutter/foundation.dart';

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

  /// Set once the user signed out here, so the sign-in screen waits for a tap
  /// instead of reopening the browser right away.
  bool signedOut = false;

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
    signedOut = false;
    await _loadProfile();
  }

  Future<void> register() async {
    await kinde.register();
    signedOut = false;
    await _loadProfile();
  }

  Future<void> signOut() async {
    try {
      await kinde.signOut();
    } catch (e) {
      // The local session is gone either way; only the browser step failed.
      debugPrint('sign-out: $e');
    }
    signedOut = true;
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
