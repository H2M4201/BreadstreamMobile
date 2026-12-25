# BreadStream Mobile

Flutter client (Android and iOS) for the
[BreadStream](https://github.com/bmsolutionsvn/Breadstream) control plane. It is
a port of the web app in that repository's `frontend/`: same endpoints and
payloads, same business rules, same English and Vietnamese strings. The backend
is unchanged.

## Run

Needs Flutter 3.50.4 or later. Android release builds need JDK 21.

```bash
flutter pub get
flutter run --dart-define=API_ORIGIN=https://your-control-plane.example.com
```

`API_ORIGIN` defaults to the production origin in `lib/utils/config.dart`.

### Sign-in

The app reads the Kinde domain and client id from `GET /api/public-config`, like
the web app, and signs in with PKCE in the system browser. Add these to the Kinde
application that client id belongs to:

- Allowed callback URL: `vn.bmsolutions.breadstream://callback`
- Allowed logout redirect URL: `vn.bmsolutions.breadstream://logout`

The scheme is also set in `android/app/build.gradle.kts` and
`ios/Runner/Info.plist`; change all three places together.

## Structure

`lib/` follows the web app's `frontend/src/`:

| Mobile | Web |
| --- | --- |
| `contexts/` | React contexts (auth, notifications), as `provider` objects |
| `utils/breadstream.dart` | `utils/breadstream.ts`, one method per endpoint |
| `utils/sse.dart` | reconnecting event stream |
| `types/` | API types |
| `views/` | one folder per screen; `views/main/hooks/live_session.dart` is the live-session store |
| `components/`, `misc/` | shared UI, layout and the HLS player |
| `locales/<lang>/messages.po` | copied from the web app |

## Translations

English source text is the message id. `messages.po` comes from the web app;
strings that exist only on mobile go in `mobile.po`. After changing either:

```bash
dart run tool/compile_locales.dart
```

A test fails if a string used in the code has no Vietnamese translation.

## Checks

```bash
flutter analyze
```

```bash
flutter test
```

CI runs both and builds an Android APK and an unsigned iOS app.

## Release

Release builds are signed with the debug key until a signing config is added in
`android/app/build.gradle.kts`. iOS needs a development team set in Xcode.
Billing opens the web checkout providers; review the App Store and Google Play
rules on in-app purchases before publishing.
