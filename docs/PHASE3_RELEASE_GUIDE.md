# SideQuest — Phase 3 Release Guide

> **Notice:** No deployment, app store upload, binary distribution, Git commit, or Git push has been performed.

## 1. Pre-Release Verification Checklist

Run on a workstation with Flutter (`>= 3.13.7` Dart SDK), Android SDK, and (for iOS) macOS + Xcode:

```bash
flutter --version
flutter pub get
flutter analyze
flutter test --coverage
```

### Verification already completed on Windows (2026-12-24)

- Flutter 3.47.8 / Dart 3.13.7; dependencies resolved successfully with `flutter pub get`.
- `flutter analyze`: passed with no issues.
- `flutter test`: all 51 tests passed.
- `flutter build apk --debug`: succeeded.
- Coverage generation, production signing, physical-device checks, and iOS builds were not performed.

## 2. Launcher Icons & Dark Splash Screen

Square 1024×1024 Mystic Grove launcher icons and dark `#0D141E` splash assets are pre-generated in:
- `assets/icons/app_icon.png` (master opaque 1024×1024 icon)
- `assets/icons/splash_emblem.png` (centered dark splash crest)
- `android/app/src/main/res/mipmap-*/ic_launcher.png`
- `android/app/src/main/res/drawable/splash_logo.png`
- `ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png` (alpha stripped for App Store compliance)
- `ios/Runner/Assets.xcassets/LaunchImage.imageset/*.png`
- `web/icons/*.png` and `web/favicon.png`

To regenerate in the future, configure `flutter_launcher_icons` (already documented in `pubspec.yaml`).

## 3. Android Release Preparation

1. The current Android `namespace`, `applicationId`, and Kotlin `MainActivity` package are all `com.example.sidequest`. This is the Flutter template placeholder, not a confirmed final team identifier. The team must select the final reverse-domain application ID before release; keep the namespace/package aligned and update `MainActivity.kt`'s package path if the namespace changes.
2. Generate and protect an upload keystore. Release signing reads `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword`. This file is git-ignored. Set `storeFile` relative to the `android/` directory. If all four values are absent, the release build has no configured signing key; it does not fall back to the debug key. No keystore or credentials are currently configured.
3. The Android debug APK was built successfully on Windows. A production-signed APK/AAB and physical-device GPS/weather behavior remain unverified. Only attempt a signed release build after the team supplies the final application ID and valid signing configuration.

## 4. iOS Release Preparation (macOS Only)

1. Open `ios/Runner.xcworkspace` in Xcode.
2. The app and RunnerTests currently use `com.example.sidequest` and `com.example.sidequest.RunnerTests`; the app identifier is a placeholder, not a selected team identifier. No `DEVELOPMENT_TEAM` is configured in the project. The team must choose the final bundle identifier and provide/select its Apple Developer Team and signing identity/provisioning profile in Xcode.
3. Confirm `NSLocationWhenInUseUsageDescription` in `ios/Runner/Info.plist` (already added).
4. Build and test on macOS with Xcode, then verify location permission behavior on a physical iPhone. No iOS build, signing, or device test was verified on Windows.
