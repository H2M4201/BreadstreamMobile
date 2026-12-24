/// Origin of the BreadStream control plane. The web app is served from it, so
/// it only knows relative URLs; a native app needs the absolute one.
///   flutter run --dart-define=API_ORIGIN=https://staging.example.com
const apiOrigin = String.fromEnvironment('API_ORIGIN', defaultValue: 'https://stream.bmsolutions.vn');

/// Custom scheme Kinde redirects back to. Must match appAuthRedirectScheme in
/// android/app/build.gradle.kts and CFBundleURLSchemes in ios/Runner/Info.plist,
/// and be listed in the Kinde application's allowed callback/logout URLs.
const authRedirectUrl = 'vn.bmsolutions.breadstream://callback';
const authLogoutRedirectUrl = 'vn.bmsolutions.breadstream://logout';
