# SideQuest — Phase 3 Project Audit

**Workspace:** GitHub repository `Maya321-wq/SideQuest`; working branch `phase3/android-release`.
**Course:** SWAPD 402 — Mobile Application Development
**Technology Stack:** Flutter & Dart (`sdk: ^3.13.7`), `shared_preferences`, `geolocator`, `http`

## 1. Repository Inspection Findings

The inspected workspace is a native Flutter/Dart application with Android and iOS project configuration. The findings below describe the audit baseline and are not a fresh audit of the current upstream main branch.

## 2. Audit of the 20 Critical Items

| # | Audit Item | Finding at Audit Baseline | Current Evidence Status |
|---|---|---|---|
| 1 | Duplicate quest reward claims | `isCompleted` checked in memory only; no immutable claim ledger across reloads/deletes | AUTOMATED TESTS PASS (claim blocking and reload coverage; not a production-store test) |
| 2 | Duplicate XP, ruby, streak, badge rewards | `streakDays` incremented +1 per quest even on same calendar day; no badge payout ledger | AUTOMATED TESTS PASS (calendar-day streak and badge reward coverage) |
| 3 | Incorrect badge progression | `_advanceLockedBadges()` incremented every locked badge indiscriminately | PARTIALLY VERIFIED (badge progression paths are tested; exhaustive category combinations are not established) |
| 4 | Badge XP bonuses not awarded | Newly unlocked badges never added `badge.xpBonus` to profile XP | AUTOMATED TESTS PASS (bonus payout and idempotency coverage) |
| 5 | Inconsistent badge totals | Seed profile had `16/32` while `initialBadges` held 6 records (4 unlocked, 2 locked); `badge_first_light` had `0/1` | AUTOMATED TESTS PASS (seed and derived badge totals) |
| 6 | Incorrect stage progression & seed data | Stage 21 listed `Est. 3 min` vs `25m`; Stages 15/19, 16/18, 20/22 shared duplicate `linkedQuestId` values | AUTOMATED TESTS PASS (stage unlock and seed-link integrity) |
| 7 | Missing GPS coords treated as success | `captureGpsReading()` defaulted `withinWaypoint = true` when `distanceMeters == null` | AUTOMATED TESTS PASS for mocked/missing-coordinate logic; physical GPS remains unverified |
| 8 | Unreliable GPS objective classification | Substring heuristics matched `"reach "`, `"arrive at "`, `"journey to "` | AUTOMATED TESTS PASS for explicit flags and legacy fallback; device behavior remains unverified |
| 9 | React state updater side effects | Not applicable — repository is pure Flutter/Dart `ChangeNotifier` | NOT APPLICABLE (Flutter architecture; no React state updater) |
| 10 | Unsafe LocalStorage parsing | `SharedPreferences` lacked `schemaVersion`, v2→v3 migration, and corrupt backup on unrecognized objects | AUTOMATED TESTS PASS (migration and malformed/unrecognized payload handling) |
| 11 | Incorrect Active Quest counts | `Quests` tab rendered `acceptedQuests` (including completed) while badge showed `activeQuestsCount` | AUTOMATED TESTS PASS (active count consistency) |
| 12 | Stale derived quest fields | `unlockedBadgesCount` / `totalBadgesCount` stored independently | AUTOMATED TESTS PASS (badge totals synchronization) |
| 13 | Quest Portal timer & objective progression | Timer ticks persisted immediately on every 600ms step | AUTOMATED TESTS PASS (elapsed-time gate and objective progression); no long-duration device test |
| 14 | Missing required artifact enforcement | `Quest.isEligibleForCompletion` ignored `requiredArtifacts` | AUTOMATED TESTS PASS (reward claim gating) |
| 15 | Incorrect class progression messages | `HeroHeader` hardcoded `"to Level N+1 nextClassTitle"` even past Level 13 | AUTOMATED TESTS PASS (rank/footer behavior) |
| 16 | Modal accessibility problems | Map notification icon was 40×40 with static label | PARTIALLY VERIFIED (reduced-motion stage-node widget tests added; assistive-technology testing was not performed) |
| 17 | Weather API fallback to invalid coords | `RealmWeather.fromOpenMeteoJson` silently defaulted missing coords to `(0.0, 0.0)` | AUTOMATED TESTS PASS for validation/cache logic; live weather API behavior remains unverified |
| 18 | Unnecessary repeated persistence writes | Every 600ms timer tick queued a full JSON snapshot write | IMPLEMENTED; write coalescing was not independently measured in this verification |
| 19 | Misleading hardcoded notifications | Adventure Map always showed amber dot and static Stage 21 message | IMPLEMENTED; notification behavior was not independently verified in this run |
| 20 | Platform permissions & splash/icon | Missing iOS `NSLocationWhenInUseUsageDescription`, lowercase Android label, white splash, placeholder icons | PARTIALLY VERIFIED (configuration/assets inspected; physical permission, iOS, and release behavior unverified) |

## 3. Current Windows Verification & Release Blockers

On 2026-12-24, Windows verification ran with Flutter 3.47.8 and Dart 3.13.7. `flutter pub get` succeeded, `flutter analyze` reported no issues, all 51 tests passed, and `flutter build apk --debug` produced `build/app/outputs/flutter-apk/app-debug.apk`. `dart format` completed for the modified Dart files.

- **Reduced motion:** The Adventure Map's continuous stage-node pulse now stops and holds a static frame when the system disables animations. Widget tests cover both normal and reduced motion.
- **Discovery labels:** The list is described as "Quest board order" (the repository's retained order); the invented reset countdown and nearby-sort claim are removed. The map card now describes navigation to the Adventure Map and is covered by a widget test.
- **Android release blocker:** `namespace`, `applicationId`, and the `MainActivity` package are currently `com.example.sidequest`. This is a template placeholder, not a team-approved final identifier. Release signing now reads the git-ignored `android/key.properties`; no keystore or credentials are present, and the release build does not use the debug key.
- **iOS release blocker:** The app uses the placeholder bundle identifier `com.example.sidequest`, and no `DEVELOPMENT_TEAM` is configured. The team must choose the final bundle ID and configure its Apple Developer Team/signing identity in Xcode.
- **Not verified:** Production-signed APK/AAB, iOS release build (Windows has no Xcode), physical-device GPS/permissions, live weather API, performance profiling, and assistive-technology behavior.
- **Low-level helper note (`GameStateRepository.awardXp`):** Remains public without a claim ledger (used internally by `harvestManaWell()` and tests); all quest reward claims must go through `completeQuest()`.
