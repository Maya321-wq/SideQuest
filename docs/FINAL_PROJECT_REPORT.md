# SideQuest — Final Project Report (SWAPD 402)

**Project Title:** SideQuest — Mystic Grove RPG
**Course:** SWAPD 402 — Mobile Application Development
**Team Members:**
- Member 1 — **Rana Hazem:** Core Architecture & Adventure Map
- Member 2 — **Leena Elsaadani:** Quest Discovery & Weather API
- Member 3 — **Dareen Emam:** Quest Portal & Native GPS
- Member 4 — **Maya Akl:** Hero's Journey, Profile, & Chronicle

## 1. Project Overview & Objectives

SideQuest transforms everyday walks, mindfulness routines, and outdoor exploration into a dark-slate Mystic Grove RPG mobile experience built natively with **Flutter and Dart**. Players explore a staged fantasy map, discover and accept real-world quests enriched with live Open-Meteo atmospheric telemetry, verify physical waypoints using native GPS, record field observations in their Hero Chronicle, equip artifacts, unlock badges, and progress through canonical class ranks.

Phase 3 focused on **data integrity, reward idempotency, strict GPS/weather validation, schema-versioned persistence, reduced-motion-aware animations, brand identity (app icon & dark splash screen), automated tests, and honest verification readiness**.

## 2. Flutter/Dart Architecture

The codebase follows a clean feature-first structure inside `lib/`:
- `lib/core/config/` — `ApiConfig` (Open-Meteo endpoint, coordinate bounds validation, 10-minute cache TTL).
- `lib/core/models/` — Immutable models (`PlayerProfile`, `Quest`, `FieldObjective`, `RequiredArtifact`, `StageNode`, `AchievementBadge`, `EquipmentItem`, `ChronicleEntry`, `RealmWeather`, `RealmNotification`, `DeviceLocationResult`) with defensive `JsonParsing`.
- `lib/core/services/` — Abstracted service boundaries for persistence (`LocalStorageService` / `SharedPreferencesLocalStorageService`), GPS (`LocationService` / `GeolocatorLocationService`), and weather (`RealmWeatherApiService`).
- `lib/core/data/` — `GameStateRepository` (`ChangeNotifier` + fine-grained `ValueNotifier`s) and `MockData` seed state.
- `lib/core/widgets/` — Reusable Mystic Grove UI components plus `Phase3Motion` reduced-motion-aware animation primitives.
- `lib/features/` — Four modular feature areas mapped directly to the four team members (`map`, `discovery`, `portal`, `journey`).

## 3. Core Features Implemented

1. **Adventure Map (Rana Hazem):** Mystic Grove landscape backdrop, Stages 15–22 waypoints with locked/active/completed state visuals, stage inspection sheet, single-harvest Mana Well (+50 XP, +250 Energy, +10 Rubies), compact hero HUD, and truthful state-derived notifications.
2. **Quest Discovery & Weather (Leena Elsaadani):** Featured legendary expedition card, bounty board search/category filtering, accurate Active Quests tab synchronized with the navigation badge, custom quest create/edit/delete sheet, and live Open-Meteo weather banner with RPG bonus hints.
3. **Quest Portal & GPS (Dareen Emam):** Quest briefing, sequential objective tracking with explicit GPS/journal classification, observation timer simulation with debounced persistence, required artifact loadout enforcement prior to reward claim, native GPS permission/accuracy handling, and quest completion celebration dialog displaying badge bonus XP.
4. **Hero's Journey, Profile, & Chronicle (Maya Akl):** Hero profile editor, canonical class rank ladder (`Novice Wayfarer` through `Astral Warden`), truthful XP bar progression footer, equipped artifact rail, category-filtered Badges of Honor grid, and full Chronicle field journal CRUD.

## 4. Persistence Architecture & Reward Integrity

Persistence uses `SharedPreferences` via `LocalStorageService` with **Schema v3** (`sidequest_realm_snapshot_v3`):
- Automatic migration from legacy `sidequest_realm_snapshot_v2` snapshots preserves existing progress.
- Non-destructive backup of corrupted raw payloads to `sidequest_realm_corrupted_backup` prevents silent data loss and surfaces recovery warnings in the UI.
- **Double-layered duplicate reward prevention:** Completing a quest requires `!isCompleted`, `!claimedRewardQuestIds.contains(questId)`, `allObjectivesCompleted`, and `allRequiredArtifactsEquipped`. Both `claimedRewardQuestIds` and `awardedBadgeIds` are persisted inside the snapshot ledger.
- **Calendar-day streaks:** `lastQuestCompletedAt` ensures multiple completions on the same day never inflate `streakDays`.
- **Debounced writes:** High-frequency timer progress ticks coalesce writes via `_persistDebounceTimer`, while completions and form edits flush immediately.

## 5. Native GPS & Open-Meteo Weather Integration

- **GPS (`GeolocatorLocationService`):** Handles disabled services, denied/permanently denied permissions, timeouts, invalid coordinate bounds, and coarse readings (>150 m accuracy). `GameStateRepository.captureGpsReading()` never treats missing target coordinates as verified waypoint arrival. iOS `Info.plist` now includes the mandatory `NSLocationWhenInUseUsageDescription`.
- **Weather (`RealmWeatherApiService`):** Validates latitude/longitude bounds prior to calling Open-Meteo, caches responses for 10 minutes per coordinate bucket (with `forceRefresh` override), removes silent `(0.0, 0.0)` Null Island fallback in `RealmWeather.fromOpenMeteoJson`, and flags when default fallback coordinates are used.

## 6. Animations, App Icon, & Splash Screen

- Added `lib/core/widgets/phase3_motion.dart` (`Phase3Motion.buildPortalRoute`, `BreathingGlow`, `FadeSlideReveal`), automatically honoring `MediaQuery.disableAnimationsOf(context)`.
- Generated a square 1024×1024 Mystic Grove compass-and-lantern app icon (opaque PNGs installed across all Android `mipmap-*` densities, iOS `AppIcon.appiconset`, and Web icons) and replaced default white launch screens with `#0D141E` dark slate splash screens featuring the centered compass emblem.

## 7. Testing, Limitations, & Conclusion

### Windows verification (2026-12-24)

- Flutter 3.47.8 / Dart 3.13.7; `flutter pub get` completed successfully.
- `dart format` completed for the modified Dart files.
- `flutter analyze` passed with no issues.
- `flutter test` passed all 51 tests, including the reduced-motion and Discovery-label/navigation widget tests.
- `flutter build apk --debug` succeeded and produced `build/app/outputs/flutter-apk/app-debug.apk`.

These are automated tests and a debug packaging check, not production-release evidence. Physical-device GPS/permission behavior, live weather API behavior, performance profiling, coverage generation, production Android signing, and iOS release builds/signing were not verified. The Android application ID and iOS bundle identifier remain the unapproved template value `com.example.sidequest`; release requires a team-selected identifier, an Android keystore and local signing configuration, and an Apple Developer Team/signing setup on macOS.

SideQuest has passing automated tests and a successful Android debug build on Windows. Production and platform-specific readiness remain conditional on the listed team decisions and device/Xcode verification.
