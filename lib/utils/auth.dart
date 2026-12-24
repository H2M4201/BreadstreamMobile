import 'dart:convert';

import 'api.dart';
import 'json.dart';

class UserInfo {
  UserInfo.fromJson(Json j)
    : id = j.str('id'),
      email = j.str('email'),
      displayName = j.str('display_name'),
      plan = j.str('plan'),
      platformRole = j.str('platform_role');

  final String id, email, displayName, plan, platformRole;

  /// Name shown in the account chrome.
  String get label => displayName.isNotEmpty ? displayName : (email.isNotEmpty ? email : 'User');
}

class ProfileFetchError implements Exception {
  ProfileFetchError(this.message, [this.status]);

  final String message;
  final int? status;

  @override
  String toString() => message;
}

/// Returns null only when the user is genuinely unauthenticated (no token or
/// the backend rejected it). Transient failures (network error, 429, 5xx) throw
/// [ProfileFetchError] so callers can retry instead of treating the user as
/// logged out.
Future<UserInfo?> getUser(API api) async {
  try {
    final token = await api.getAccessToken();
    if (token == null) return null;
    final res = await api.client.get(api.uri('/auth/me'), headers: {'Authorization': 'Bearer $token'});
    if (res.statusCode == 401 || res.statusCode == 403) return null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ProfileFetchError('profile fetch failed: ${res.statusCode}', res.statusCode);
    }
    return UserInfo.fromJson(jsonDecode(utf8.decode(res.bodyBytes)) as Json);
  } on ProfileFetchError {
    rethrow;
  } catch (_) {
    throw ProfileFetchError('network error fetching profile');
  }
}
