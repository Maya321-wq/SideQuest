# SideQuest — Phase 3 Testing Report

## Windows Verification Results (2026-12-24)

Flutter dependencies were installed successfully on Windows with Flutter 3.47.8
and Dart 3.13.7.

- `dart format` on the modified Dart files: completed; no formatting changes remained.
- `flutter analyze`: passed, no issues found.
- `flutter test`: passed, all 51 tests.
- `flutter build apk --debug`: passed; created
  `build/app/outputs/flutter-apk/app-debug.apk`.

The test suite uses local/mock services and does not establish physical-device GPS
behavior or live weather API behavior. Performance profiling, production APK
signing, and iOS release builds were not performed. iOS builds require macOS/Xcode;
they were not verified from Windows.

## Automated Test Suites Prepared

1. **`test/features/portal/quest_reward_claim_test.dart`**
   - Rapid double-claim prevention (single XP payout, ledger marked true).
   - Required artifact gate blocks completion when artifacts are stowed.
   - Incomplete quest cannot claim reward.
2. **`test/phase3_integrity_and_logic_test.dart`**
   - Badge seed totals match actual badge collection (`4/6`).
   - Same-day multi-quest completion preserves streak using non-GPS custom quests; next calendar day increments by +1.
   - Claimed quest rewards stay blocked across repository reload from storage.
   - `activeQuests.length == activeQuestsCount` after quest completion.
   - Custom title `"Reach out to a hiking buddy"` is not misclassified as GPS.
   - Legacy objective subtitle `"Requires GPS verification"` remains GPS-enforced.
   - Missing waypoint coordinates never verify GPS arrival.
   - Invalid weather coordinates rejected before HTTP request.
   - Open-Meteo response cached inside 10-minute TTL window; `forceRefresh` bypasses cache.
   - Missing response coordinates throw `FormatException` (no Null Island fallback).
   - Legacy v2 snapshot migrates to v3 with synchronized badge totals and backfilled ledgers.
   - Unrecognized JSON schema objects (`{"unrelated": true}`) are backed up to `corruptedBackupKey` before throwing `StorageException`.
   - Badge XP bonus (`awardedBadgeIds`) is awarded at most once, including after storage reload.
   - `PlayerProfile.progressionFooterLabel` accurately displays next rank milestone and Master Rank.
   - Stage 21 completion unlocks Stage 22 (`StageStatus.active`).
   - Every seed stage (15–22) has a unique `linkedQuestId` consistent with its completion status.
3. **`test/widget_test.dart`**
   - Smoke initialization and primary tab switching (`Map`, `Quests`, `Discovery`, `Journey`).
4. **`test/features/map/stage_node_widget_test.dart`**
   - Confirms the active stage node pulses with normal motion and remains static when reduced motion is enabled.
5. **`test/features/discovery/quest_discovery_screen_test.dart`**
   - Confirms Discovery omits the fabricated reset and nearby-sort claims and that its Adventure Map card selects the Map tab.

## Existing Phase 2 Tests Updated & Audited

- **`test/phase2_persistence_and_services_test.dart`** — Updated `quest_full_chain` expected XP (`350` → `550` with `200` `badge_near_unlock` bonus), equipped `req_parchment` before completing `quest_whispering_shrine`, and passed `forceRefresh: true` in the weather 503 retry test to bypass the 10-minute TTL cache.
- **`test/phase2_forms_widget_test.dart`** — Equipped `req_parchment` before tapping `CLAIM +350 XP` to align with required artifact enforcement.
- **`test/features/portal/quest_portal_screen_test.dart`** — Rewritten to remove the non-existent `now:` parameter and stale UI strings, now testing real `QuestPortalScreen` objective states, incomplete blocking, required artifact gating, and single reward claim with the `Quest Complete` modal.
- **`test/features/portal/quest_reward_claim_test.dart` & `test/widget_test.dart`** — Added `SharedPreferences.setMockInitialValues(<String, Object>{})` (and initialization wait loop in `widget_test.dart`).
- **Production fixes surfaced by `flutter test`:** Included `'gps logged'` in `FieldObjective.requiresGpsVerification` legacy fallback, persisted `isGpsObjective: true` and refreshed completed GPS subtitles on fresh on-waypoint check-ins inside `captureGpsReading()`, and preserved custom user-edited class titles on level-up inside `_applyXpDelta()`.

## How to Execute Locally

```bash
flutter pub get
dart format lib/core/widgets/phase3_motion.dart lib/features/map/widgets/stage_node_widget.dart lib/features/discovery/quest_discovery_screen.dart test/features/map/stage_node_widget_test.dart test/features/discovery/quest_discovery_screen_test.dart
flutter analyze
flutter test
flutter build apk --debug
```

`flutter test --coverage` and production/release builds were not run as part of this verification.
