# SideQuest — Team Presentation Outline (SWAPD 402)

## Opening (All Members — 1 min)
- Problem statement: turning daily walks & outdoor habits into an engaging RPG loop.
- Why Flutter & Dart: single native codebase for Android & iOS with offline-first persistence.

## Member 1 — Rana Hazem (Core Architecture & Adventure Map — 2 min)
- `GameStateRepository`, `SharedPreferences` Schema v3 migration, and corrupt backup recovery.
- Mystic Grove map (Stages 15–22), stage unlocking, single-harvest Mana Well.
- Dynamic notifications replacing static hardcoded bell indicator.
- Square Mystic Grove launcher icon & dark `#0D141E` splash screens.

## Member 2 — Leena Elsaadani (Quest Discovery & Weather API — 2 min)
- Featured legendary quest card, search, category filters, and accurate Active Quests tab count.
- Custom quest CRUD with rollback-safe persistence.
- Live Open-Meteo integration: coordinate validation, 10-minute TTL caching, RPG bonus hints, and elimination of Null Island fallback.

## Member 3 — Dareen Emam (Quest Portal & Native GPS — 2 min)
- Sequential objectives with explicit `isGpsObjective` & journal classifications.
- Required artifact enforcement before claiming rewards.
- Native `geolocator` integration: permissions, accuracy check (>150 m rejected), strict null-coordinate rejection, iOS `NSLocationWhenInUseUsageDescription`.
- Double-layered duplicate reward prevention (`claimedRewardQuestIds`) & debounced timer persistence.

## Member 4 — Maya Akl (Hero's Journey, Profile, & Chronicle — 2 min)
- Canonical class rank ladder (`Novice Wayfarer` → `Astral Warden`) & truthful XP progression footer.
- Badges of Honor grid: synced totals (`4/6`), category-aware unlocking, and actual badge XP bonus payouts.
- Calendar-day streak tracking (`lastQuestCompletedAt`).
- Chronicle field journal CRUD with optional GPS stamps.

## Closing & Verification (All Members — 1 min)
- Automated test suites (`quest_reward_claim_test.dart`, `phase3_integrity_and_logic_test.dart`, `widget_test.dart`).
- Honest summary of remaining local verification commands (`flutter analyze`, `flutter test`, physical device GPS check).
