# SideQuest — Mystic Grove RPG (Flutter & Dart)

SWAPD 402 Mobile Application Development project transforming outdoor exploration into an RPG adventure built with **Flutter** and **Dart**.

## Team Responsibilities
- **Member 1 — Rana Hazem:** Core Architecture & Adventure Map (`lib/features/map/`)
- **Member 2 — Leena Elsaadani:** Quest Discovery & Weather API (`lib/features/discovery/`)
- **Member 3 — Dareen Emam:** Quest Portal & Native GPS (`lib/features/portal/`)
- **Member 4 — Maya Akl:** Hero's Journey, Profile, & Chronicle (`lib/features/journey/`)

## Key Features (Phase 3)
- **Adventure Map:** Mystic Grove stages 15–22, stage unlocking, single-harvest Mana Well, real state-derived notifications.
- **Quest Discovery & Live Weather:** Search/filter, accurate active quest counts, custom quest CRUD, Open-Meteo integration with bounds validation & 10-minute TTL caching.
- **Quest Portal & Native GPS:** Sequential objectives with explicit GPS/journal flags, artifact enforcement, `geolocator` permission & accuracy validation, duplicate reward claim ledger (`claimedRewardQuestIds`), debounced timer saves.
- **Hero's Journey & Chronicle:** Canonical rank ladder, synced badge totals, badge XP bonuses, calendar-day streak tracking, full field journal CRUD.
- **Polish:** Reduced-motion-aware `Phase3Motion` animations, custom square Mystic Grove launcher icon (Android, iOS, Web), dark `#0D141E` splash screens.

## Local Development & Verification

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

### Windows verification (2026-12-24)

- Flutter 3.47.8 / Dart 3.13.7; `flutter pub get` completed successfully.
- `flutter analyze`: no issues found.
- `flutter test`: all 51 tests passed.
- `flutter build apk --debug`: succeeded (`build/app/outputs/flutter-apk/app-debug.apk`).
- Physical-device GPS, live weather behavior, performance profiling, production APK
  signing, and iOS release builds have not been verified.
- Android and iOS still use the placeholder application/bundle identifier
  `com.example.sidequest`; the team must select the final identifier before release.

## Documentation
- `docs/PHASE3_PROJECT_AUDIT.md`
- `docs/PHASE3_IMPLEMENTATION_PLAN.md`
- `docs/PHASE3_TESTING_REPORT.md`
- `docs/PHASE3_RELEASE_GUIDE.md`
- `docs/FINAL_PROJECT_REPORT.md`
- `docs/TEAM_PRESENTATION_OUTLINE.md`
