# SideQuest — Phase 3 Implementation Plan

## Execution Sequence

1. **Repository Baseline**: Inspected the existing local SideQuest Flutter workspace; no Git remote or repository metadata is configured.
2. **Core Data & Reward Integrity**:
   - Add Schema v3 persistence with v2 migration and corrupt payload backup.
   - Add persisted `claimedRewardQuestIds` and `awardedBadgeIds` ledgers.
   - Enforce `allRequiredArtifactsEquipped` in `Quest.isEligibleForCompletion`.
   - Award `badge.xpBonus` upon newly unlocked badges and sync badge totals with the badge collection.
   - Track real calendar-day streaks using `lastQuestCompletedAt`.
   - Add canonical class rank ladder and truthful `progressionFooterLabel`.
3. **GPS & Weather Hardening**:
   - Add explicit `isGpsObjective` flag on `FieldObjective`.
   - Reject missing/null target coordinates and inaccurate fixes (>150 m) in GPS verification.
   - Add iOS `NSLocationWhenInUseUsageDescription`.
   - Add Open-Meteo coordinate bounds validation, 10-minute TTL caching, and remove Null Island fallback.
4. **Animations, Icons, & Dark Splash**:
   - Add `Phase3Motion` reduced-motion-aware transitions (`FadeSlideReveal`, `BreathingGlow`, `buildPortalRoute`).
   - Generate square 1024×1024 Mystic Grove launcher icon and dark `#0D141E` splash emblem across Android, iOS, and Web.
5. **Testing & Documentation**:
   - Update `quest_reward_claim_test.dart` and `widget_test.dart`.
   - Add `phase3_integrity_and_logic_test.dart`.
   - Complete all SWAPD 402 Phase 3 documentation reports and README.
6. **Windows Verification (2026-12-24)**:
   - `flutter pub get` completed successfully with Flutter 3.47.8 / Dart 3.13.7.
   - `dart format` completed for the modified Dart files.
   - `flutter analyze` passed with no issues; `flutter test` passed all 51 tests.
   - `flutter build apk --debug` succeeded.
   - Coverage, production Android signing, physical-device GPS/weather behavior, performance profiling, and iOS/Xcode signing remain unverified. The team must select the final application/bundle identifier and provide Android signing credentials before a production release.
