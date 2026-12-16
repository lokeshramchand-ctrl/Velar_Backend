# Velar

A financial analyst in your pocket - a Flutter mobile client for the Velar backend. Add a Google Pay statement PDF and Velar turns it into a period-based overview, ranked signals, recurring-payment detection, and a searchable transaction activity feed. See `docs/DESIGN_SPEC.md` for the full design spec and `docs/API_REFERENCE.md` for the backend contract this app is built against.

## Prerequisites

- Flutter SDK matching `environment.sdk` in `pubspec.yaml` (`^3.12.1`).
- A running instance of the Velar backend (see the repo root `../`) reachable from wherever you run the app.
- An issued `X-Velar-API-Key` value for that backend (see the backend's own docs for issuance - there is no client-facing signup for this key).

## Configuration

The app talks to one backend, set at build time: `apiBaseUrl` in `lib/core/config/api_environment.dart` defaults to `https://velar.deploy.lokeshrc.me/`. For a local backend, pass `--dart-define=VELAR_API_BASE_URL=http://10.0.2.2:8000/` (Android emulator) or your machine's LAN address (physical device).

The one value that's still build-time only, via `--dart-define=VELAR_API_KEY=...`, is the `X-Velar-API-Key` header sent on every request - it has no usable default and must always be passed (falls back to a `velar_test_key_123` placeholder otherwise; see `lib/core/config/app_config.dart`).

On Android, cleartext HTTP is permitted app-wide (`network_security_config.xml` explains why: a LAN address like `http://192.168.1.5:9850/` can't be allowlisted by range). On a physical phone, `10.0.2.2` (the Localhost preset) doesn't exist - use Custom with your computer's LAN address, or `adb reverse tcp:9850 tcp:9850` plus Custom `http://localhost:9850/`.

## Running locally

```
flutter pub get
flutter run --dart-define=VELAR_API_KEY=your-api-key-here
```

Defaults to the deployed backend; switch to Profile > Developer > "API server" > Localhost once the app is running to target a backend on your own machine instead.

## Building a release APK

```
flutter build apk --release \
  --dart-define=VELAR_API_BASE_URL=https://your-production-host \
  --dart-define=VELAR_API_KEY=your-production-api-key
```

Before this is Play-Store-publishable, `android/app/build.gradle.kts`'s release `signingConfig` still needs to be pointed at a real upload keystore - it currently signs with the debug keystore (see the `TODO` there and [Flutter's signing guide](https://docs.flutter.dev/deployment/android#sign-the-app)). The release build type already has R8 minification/resource shrinking enabled.

App icons (`android/app/src/main/res/mipmap-*`, `ios/Runner/Assets.xcassets/AppIcon.appiconset`) are still Flutter's default placeholder - swap in Velar's actual mark before shipping.

## Development

```
flutter analyze   # static analysis - should report no issues
flutter test      # widget/unit tests
```

Architecture notes for contributors:
- Clean Architecture, feature-first: `lib/features/<feature>/{data,domain,presentation}`.
- State management is **classic Riverpod** (`Provider`/`FutureProvider`/`NotifierProvider`/`AsyncNotifierProvider`), not the `@riverpod` code-generator - a resolved `riverpod_generator` → `analyzer` version conflict made codegen unusable in this environment, so don't reintroduce it without re-solving that.
- `build.yaml` sets `json_serializable`'s `field_rename: snake` globally to match the backend's snake_case JSON without per-field `@JsonKey` annotations.
