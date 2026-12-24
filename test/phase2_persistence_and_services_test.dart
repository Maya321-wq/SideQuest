import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sidequest/core/data/game_state_repository.dart';
import 'package:sidequest/core/data/mock_data.dart';
import 'package:sidequest/core/models/achievement_badge.dart';
import 'package:sidequest/core/models/chronicle_entry.dart';
import 'package:sidequest/core/models/device_location_result.dart';
import 'package:sidequest/core/models/equipment_item.dart';
import 'package:sidequest/core/models/field_objective.dart';
import 'package:sidequest/core/models/player_profile.dart';
import 'package:sidequest/core/models/quest.dart';
import 'package:sidequest/core/models/realm_weather.dart';
import 'package:sidequest/core/models/required_artifact.dart';
import 'package:sidequest/core/models/stage_node.dart';
import 'package:sidequest/core/services/local_storage_service.dart';
import 'package:sidequest/core/services/location_service.dart';
import 'package:sidequest/core/services/realm_weather_api_service.dart';

class _FakeLocationService implements LocationService {
  _FakeLocationService(this.resultToReturn);

  DeviceLocationResult resultToReturn;
  bool throwOnLookup = false;
  Duration delay = Duration.zero;
  bool openedSettings = false;
  int lookupCalls = 0;

  @override
  Future<DeviceLocationResult> getCurrentLocation() async {
    lookupCalls += 1;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (throwOnLookup) {
      throw Exception('Simulated GPS plugin failure');
    }
    return resultToReturn;
  }

  @override
  Future<bool> openPermissionSettings() async {
    openedSettings = true;
    return true;
  }

  @override
  double distanceBetweenMeters({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    const double earthRadiusMeters = 6371000.0;
    final double dLat = (endLatitude - startLatitude) * (math.pi / 180.0);
    final double dLng = (endLongitude - startLongitude) * (math.pi / 180.0);
    final double lat1 = startLatitude * (math.pi / 180.0);
    final double lat2 = endLatitude * (math.pi / 180.0);
    final double a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dLng / 2), 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }
}

class _FakeControlledStorageService implements LocalStorageService {
  PersistedGameSnapshot? storedSnapshot;
  final List<String> operationLog = <String>[];
  int failNextSaves = 0;
  Duration saveDelay = Duration.zero;

  @override
  Future<PersistedGameSnapshot?> loadSnapshot() async {
    operationLog.add('load');
    return storedSnapshot;
  }

  @override
  Future<void> saveSnapshot(PersistedGameSnapshot snapshot) async {
    final int writeIndex = operationLog.length + 1;
    operationLog.add(
      'save_start#$writeIndex(xp:${snapshot.playerProfile.totalXp})',
    );
    if (saveDelay > Duration.zero) {
      await Future<void>.delayed(saveDelay);
    }
    if (failNextSaves > 0) {
      failNextSaves -= 1;
      operationLog.add('save_fail#$writeIndex');
      throw const StorageException('Simulated disk write failure.');
    }
    storedSnapshot = snapshot;
    operationLog.add(
      'save_done#$writeIndex(xp:${snapshot.playerProfile.totalXp})',
    );
  }

  @override
  Future<void> clearSnapshot() async {
    operationLog.add('clear_start');
    if (saveDelay > Duration.zero) {
      await Future<void>.delayed(saveDelay);
    }
    storedSnapshot = null;
    operationLog.add('clear_done');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Persistence, Complete Round-Trip & Serialization Safety', () {
    test('persists profile, custom quests, chronicles, equipment, badges, stages, and selected stage across restarts', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences roundTripPrefs =
          await SharedPreferences.getInstance();
      DateTime currentTime = DateTime(2026, 1, 1);
      final GameStateRepository sessionA = GameStateRepository(
        storageService: SharedPreferencesLocalStorageService(
          preferences: roundTripPrefs,
        ),
        locationService: _FakeLocationService(
          const DeviceLocationResult(
            status: DeviceLocationStatus.denied,
            message: 'Denied in test',
          ),
        ),
        now: () => currentTime,
      );
      await sessionA.initialize(fetchWeather: false);

      await sessionA.updatePlayerProfile(
        name: 'Aria Mistwalker',
        mapAlias: 'Silver Fox',
        classTitle: 'Astral Warden',
        currentChapter: 'CHAPTER 4: SUNKEN PEAKS',
      );
      sessionA.toggleEquipmentItem('eq_adventure_hood');
      sessionA.toggleQuestSaved('quest_whispering_shrine');
      sessionA.toggleRequiredArtifact(
        'quest_whispering_shrine',
        'req_parchment',
      );
      expect(sessionA.harvestManaWell(), isTrue);
      expect(
        sessionA.updateObjectiveProgress(
          questId: 'quest_whispering_shrine',
          objectiveId: 'obj_ws_2',
          progress: 1.0,
          remainingSeconds: 0,
          status: ObjectiveStatus.completed,
        ),
        isFalse,
      );
      expect(
        sessionA.startObjectiveTimer(
          questId: 'quest_whispering_shrine',
          objectiveId: 'obj_ws_2',
        ),
        isTrue,
      );
      currentTime = currentTime.add(const Duration(seconds: 320));
      expect(
        sessionA.advanceObjectiveTimer(
          questId: 'quest_whispering_shrine',
          objectiveId: 'obj_ws_2',
        ),
        isTrue,
      );
      await sessionA.createChronicleEntry(
        title: 'Shrine Revelation',
        notes: 'Carved runes pulsed beneath the waterfall.',
        questId: 'quest_whispering_shrine',
        questTitle: 'Whispering Shrine Expedition',
      );
      expect(sessionA.completeQuest('quest_whispering_shrine'), 350);
      sessionA.selectStage(20);
      final Quest customQuest = await sessionA.createQuest(
        title: 'Twilight Ridge Walk',
        locationName: 'Cedar Overlook',
        description: 'Walk quietly along the cedar ridge at sunset.',
        durationMinutes: 25,
        xpReward: 220,
        bonusReward: 'Amber Charm',
        category: QuestCategory.wilderness,
        difficulty: QuestDifficulty.moderate,
        primaryObjectiveTitle: 'Complete 25 minutes on the cedar ridge trail',
      );
      final ChronicleEntry createdEntry = await sessionA.createChronicleEntry(
        title: 'Owl Spotted at Dusk',
        notes: 'Heard distant echoes near the upper stone cairn.',
        moodTag: 'Discovery',
        questId: customQuest.id,
        questTitle: customQuest.title,
      );
      await Future<void>.delayed(const Duration(milliseconds: 20));
      sessionA.dispose();

      // Simulate cold restart with brand-new repository
      final GameStateRepository sessionB = GameStateRepository(
        storageService: SharedPreferencesLocalStorageService(
          preferences: roundTripPrefs,
        ),
      );
      await sessionB.initialize(fetchWeather: false);

      expect(sessionB.recoveryWarnings, isEmpty);
      expect(sessionB.storageError, isNull);

      // Profile assertions
      expect(sessionB.playerProfile.name, 'Aria Mistwalker');
      expect(sessionB.playerProfile.mapAlias, 'Silver Fox');
      expect(sessionB.playerProfile.classTitle, 'Astral Warden');
      expect(sessionB.playerProfile.level, 13);

      // Equipment assertions
      final EquipmentItem hood = sessionB.equipment.firstWhere(
        (EquipmentItem e) => e.id == 'eq_adventure_hood',
      );
      expect(hood.isEquipped, isFalse);
      expect(hood.hasIndicatorDot, isFalse);

      // Badge assertions (locked badges advanced from quest completion)
      final AchievementBadge dragonTamer = sessionB.badges.firstWhere(
        (AchievementBadge b) => b.id == 'badge_dragon_tamer',
      );
      final AchievementBadge highSummoner = sessionB.badges.firstWhere(
        (AchievementBadge b) => b.id == 'badge_high_summoner',
      );
      expect(dragonTamer.currentProgress, 3);
      expect(highSummoner.currentProgress, 8);

      // Stage progress & selected stage assertions
      final StageNode stage21 = sessionB.stages.firstWhere(
        (StageNode s) => s.stageNumber == 21,
      );
      final StageNode stage22 = sessionB.stages.firstWhere(
        (StageNode s) => s.stageNumber == 22,
      );
      expect(stage21.status, StageStatus.completed);
      expect(stage21.statusBannerText, 'STAGE CONQUERED');
      expect(stage22.status, StageStatus.active);
      expect(stage22.statusBannerText, 'NEW PORTAL UNLOCKED');
      expect(sessionB.selectedStageNumberNotifier.value, 20);
      expect(sessionB.manaWellHarvested, isTrue);

      // Quest & artifact & chronicle assertions
      final Quest shrine = sessionB.getQuestById('quest_whispering_shrine');
      expect(shrine.isCompleted, isTrue);
      expect(shrine.isSaved, isTrue);
      expect(
        shrine.requiredArtifacts
            .firstWhere((a) => a.id == 'req_parchment')
            .isEquipped,
        isTrue,
      );
      expect(sessionB.quests.any((Quest q) => q.id == customQuest.id), isTrue);
      expect(
        sessionB.chronicleEntries.any(
          (ChronicleEntry c) => c.title == 'Owl Spotted at Dusk',
        ),
        isTrue,
      );

      // Verify CRUD Update + Delete after restart
      await sessionB.updateQuest(
        questId: customQuest.id,
        title: 'Twilight Ridge Walk II',
        locationName: 'High Overlook',
        description: 'Extended ridge walk before starlight.',
        durationMinutes: 30,
        xpReward: 260,
        bonusReward: 'Star Seal',
        category: QuestCategory.wilderness,
        difficulty: QuestDifficulty.hard,
      );
      expect(
        sessionB.getQuestById(customQuest.id).title,
        'Twilight Ridge Walk II',
      );
      expect(await sessionB.deleteQuest(customQuest.id), isTrue);
      expect(await sessionB.deleteQuest('quest_whispering_shrine'), isFalse);
      expect(createdEntry.title, 'Owl Spotted at Dusk');

      sessionB.dispose();
    });

    test('handles wrong types, out-of-range coordinates, NaN/Infinity, negative counters, and partial collection corruption without losing valid records', () async {
      // Direct model-level NaN / Infinity / coordinate guards
      final Quest malformedQuest = Quest.fromJson(<String, dynamic>{
        'id': 42,
        'title': null,
        'durationMinutes': double.nan,
        'xpReward': -999,
        'category': 'not_a_category',
        'difficulty': 123,
        'isAccepted': 'yes',
        'targetLatitude': 95.5,
        'targetLongitude': -181.2,
        'objectives': 'invalid_list',
        'requiredArtifacts': <dynamic>[123, null],
      });
      expect(malformedQuest.id, 'quest_custom');
      expect(malformedQuest.title, 'Untitled Quest');
      expect(malformedQuest.durationMinutes, 20);
      expect(malformedQuest.xpReward, 0);
      expect(malformedQuest.hasTargetCoordinates, isFalse);
      expect(malformedQuest.targetLatitude, isNull);
      expect(malformedQuest.targetLongitude, isNull);

      final ChronicleEntry invalidCoordEntry = ChronicleEntry.fromJson(
        <String, dynamic>{
          'id': 'c_1',
          'title': 'Valid Title',
          'notes': 'Valid Note',
          'createdAt': 'bad-date',
          'updatedAt': 999,
          'latitude': 47.61,
          'longitude': double.infinity,
        },
      );
      expect(invalidCoordEntry.title, 'Valid Title');
      expect(invalidCoordEntry.hasCoordinates, isFalse);
      expect(invalidCoordEntry.latitude, isNull);
      expect(invalidCoordEntry.longitude, isNull);

      final StageNode badStage = StageNode.fromJson(<String, dynamic>{
        'stageNumber': -5,
        'xpReward': -200,
        'normalizedX': double.nan,
        'normalizedY': 4.5,
        'status': 999,
      });
      expect(badStage.stageNumber, inInclusiveRange(1, 999));
      expect(badStage.xpReward, 0);
      expect(badStage.normalizedX, 0.5);
      expect(badStage.normalizedY, 1.0);
      expect(badStage.status, StageStatus.locked);

      final PlayerProfile clampedProfile = PlayerProfile.fromJson(
        <String, dynamic>{
          'name': 999,
          'level': 50000,
          'currentXp': -100,
          'requiredXp': 5,
          'totalXp': 99999999999,
          'unlockedBadgesCount': 999,
          'totalBadgesCount': 10,
          'rubies': -50,
          'energy': -10,
        },
      );
      expect(clampedProfile.name, 'Kaelen Swiftwind');
      expect(clampedProfile.level, 999);
      expect(clampedProfile.requiredXp, 100);
      expect(clampedProfile.currentXp, 0);
      expect(clampedProfile.totalXp, 100000000);
      expect(clampedProfile.unlockedBadgesCount, 10);
      expect(clampedProfile.rubies, 0);
      expect(clampedProfile.energy, 0);

      // Snapshot-level partial corruption recovery in storage
      final Map<String, dynamic> partialCorruptSnapshot = <String, dynamic>{
        'version': 2,
        'playerProfile': <String, dynamic>{
          'id': 'hero_custom',
          'name': 'Recovered Hero',
          'level': 14,
          'currentXp': 200,
          'requiredXp': 1050,
          'totalXp': 6400,
          'rubies': -30, // invalid negative counter -> clamped to 0
        },
        'quests': <dynamic>[
          MockData.initialQuests.first.toJson(),
          'corrupted_quest_item',
          <String, dynamic>{
            'id': 'custom_valid_recovered',
            'title': 'Recovered Custom Quest',
            'targetLatitude': 120.0, // out of range -> dropped
            'targetLongitude': -122.3,
            'objectives': <dynamic>[],
            'requiredArtifacts': <dynamic>[],
          },
        ],
        'stages': MockData.initialStages.map((s) => s.toJson()).toList(),
        'equipment': 'corrupted_non_list_equipment', // triggers seeded equipment fallback
        'badges': MockData.initialBadges.map((b) => b.toJson()).toList(),
        'chronicleEntries': <dynamic>[
          <String, dynamic>{
            'id': 'valid_c',
            'title': 'Surviving Chronicle Entry',
            'notes': 'Must survive despite invalid coords.',
            'latitude': 92.0,
            'longitude': -122.0,
          },
          12345, // isolated non-object element
        ],
        'manaWellHarvested': 'not_a_bool',
        'selectedStageNumber': 99999,
      };

      SharedPreferences.setMockInitialValues(<String, Object>{
        SharedPreferencesLocalStorageService.snapshotKey: jsonEncode(
          partialCorruptSnapshot,
        ),
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final GameStateRepository repo = GameStateRepository(
        storageService: SharedPreferencesLocalStorageService(
          preferences: prefs,
        ),
      );
      await repo.initialize(fetchWeather: false);

      expect(repo.isInitialized, isTrue);
      expect(repo.storageError, isNull);
      expect(repo.recoveryWarnings, isNotEmpty);

      // Valid user progress survived partial corruption!
      expect(repo.playerProfile.name, 'Recovered Hero');
      expect(repo.playerProfile.level, 14);
      expect(repo.playerProfile.rubies, 0);
      expect(
        repo.quests.any((Quest q) => q.id == 'custom_valid_recovered'),
        isTrue,
      );
      final Quest recoveredQuest = repo.getQuestById('custom_valid_recovered');
      expect(recoveredQuest.hasTargetCoordinates, isFalse);
      expect(repo.chronicleEntries.length, 1);
      expect(repo.chronicleEntries.first.title, 'Surviving Chronicle Entry');
      expect(repo.chronicleEntries.first.hasCoordinates, isFalse);
      // Only corrupted equipment collection fell back to seeded equipment
      expect(repo.equipment.length, MockData.initialEquipment.length);
      // Invalid selected stage safely resolved to valid stage
      expect(repo.selectedStageNumberNotifier.value, 21);

      // Subsequent save succeeds cleanly and persists recovered clean state
      await repo.updatePlayerProfile(
        name: 'Recovered Hero II',
        mapAlias: 'Little Fox',
        classTitle: 'Mystic Scout',
        currentChapter: 'CHAPTER 3: THE MIST LANDS',
      );
      repo.dispose();

      final GameStateRepository reloaded = GameStateRepository(
        storageService: SharedPreferencesLocalStorageService(
          preferences: prefs,
        ),
      );
      await reloaded.initialize(fetchWeather: false);
      expect(reloaded.recoveryWarnings, isEmpty);
      expect(reloaded.playerProfile.name, 'Recovered Hero II');
      expect(reloaded.chronicleEntries.length, 1);
      reloaded.dispose();
    });

    test('serializes initialization, FIFO writes, failure recovery, and resetAllProgress cleanly', () async {
      final _FakeControlledStorageService controlledStorage =
          _FakeControlledStorageService()
            ..saveDelay = const Duration(milliseconds: 15);
      final GameStateRepository repo = GameStateRepository(
        storageService: controlledStorage,
      );

      // First-run initialize writes through _persistChain
      final Future<void> initFuture = repo.initialize(fetchWeather: false);
      await initFuture;
      expect(controlledStorage.storedSnapshot, isNotNull);
      expect(
        controlledStorage.operationLog.any(
          (String s) => s.startsWith('save_done#'),
        ),
        isTrue,
      );

      // Enqueue failing write, followed by two valid writes -> queue must recover cleanly!
      controlledStorage.failNextSaves = 1;
      repo.awardXp(100);
      repo.awardXp(200);
      await repo.updatePlayerProfile(
        name: 'FIFO Hero',
        mapAlias: 'Swift',
        classTitle: 'Scout',
        currentChapter: 'CH 5',
      );

      expect(repo.storageError, isNull);
      expect(controlledStorage.storedSnapshot!.playerProfile.name, 'FIFO Hero');
      expect(
        controlledStorage.storedSnapshot!.playerProfile.totalXp,
        5720, // 5420 + 100 + 200
      );

      // Enqueue slow mutation then immediate resetAllProgress -> reset wins in FIFO order!
      repo.awardXp(500);
      await repo.resetAllProgress();
      expect(
        controlledStorage.storedSnapshot!.playerProfile.name,
        'Kaelen Swiftwind',
      );
      expect(controlledStorage.storedSnapshot!.playerProfile.totalXp, 5420);

      repo.dispose();
    });

    test(
      'recovers from totally corrupted JSON string without crashing',
      () async {
        SharedPreferences.setMockInitialValues(<String, Object>{
          SharedPreferencesLocalStorageService.snapshotKey: '{corrupted_json',
        });
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final GameStateRepository repository = GameStateRepository(
          storageService: SharedPreferencesLocalStorageService(
            preferences: prefs,
          ),
        );
        await repository.initialize(fetchWeather: false);

        expect(repository.isInitialized, isTrue);
        expect(repository.storageError, isNotNull);
        expect(repository.playerProfile.name, 'Kaelen Swiftwind');

        await repository.resetAllProgress();
        expect(repository.storageError, isNull);
        repository.dispose();
      },
    );
  });

  group('Quest Progression, Objective Locks, Badges & Reward Idempotency', () {
    test('blocks locked objectives, premature quest completion, and journal/GPS shortcuts; awards XP and badges once', () async {
      // Seed a storage snapshot with a badge 1 step away from unlocking and
      // an unverified GPS objective on a test quest to test full GPS->Timer->Journal chain.
      final List<AchievementBadge> badgesWithNearUnlock = <AchievementBadge>[
        ...MockData.initialBadges,
        const AchievementBadge(
          id: 'badge_near_unlock',
          title: 'Grove Pathfinder',
          description: 'Conquer 3 sacred groves',
          loreDetails: 'Unlocked upon completing one more expedition.',
          category: BadgeCategory.mastery,
          xpBonus: 200,
          icon: Icons.explore_rounded,
          isUnlocked: false,
          currentProgress: 2,
          targetProgress: 3,
        ),
      ];

      const Quest fullChainQuest = Quest(
        id: 'quest_full_chain',
        title: 'Sanctum Trial',
        description: 'Verify GPS, meditate, and log chronicle.',
        briefing: 'Full progression verification.',
        category: QuestCategory.mysticGrove,
        disciplineTag: 'Mindful',
        difficulty: QuestDifficulty.moderate,
        durationMinutes: 15,
        distanceLabel: '0.2 leagues',
        locationName: 'Test Shrine',
        xpReward: 350,
        bonusReward: 'Sun Crest',
        icon: Icons.explore_rounded,
        isAccepted: true,
        isGpsSynchronized: false,
        targetLatitude: 47.6145,
        targetLongitude: -122.3382,
        objectives: <FieldObjective>[
          FieldObjective(
            id: 'obj_chain_1_gps',
            title: 'Reach the Test Shrine waypoint',
            subtitle: 'Requires GPS verification',
            status: ObjectiveStatus.inProgress,
            progress: 0.25,
          ),
          FieldObjective(
            id: 'obj_chain_2_timer',
            title: 'Focus quietly for 10 minutes',
            subtitle: 'Timer step',
            status: ObjectiveStatus.locked,
          ),
          FieldObjective(
            id: 'obj_chain_3_journal',
            title: 'Inscribe discovery in your field journal',
            subtitle: 'Chronicle step',
            status: ObjectiveStatus.locked,
          ),
        ],
        requiredArtifacts: <RequiredArtifact>[],
      );

      final _FakeControlledStorageService storage =
          _FakeControlledStorageService()
            ..storedSnapshot = PersistedGameSnapshot(
              playerProfile: MockData.initialPlayerProfile,
              quests: <Quest>[...MockData.initialQuests, fullChainQuest],
              stages: MockData.initialStages,
              equipment: MockData.initialEquipment,
              badges: badgesWithNearUnlock,
              chronicleEntries: MockData.initialChronicleEntries,
              manaWellHarvested: false,
              selectedStageNumber: 21,
            );

      final _FakeLocationService fakeGps = _FakeLocationService(
        DeviceLocationResult(
          status: DeviceLocationStatus.granted,
          message: 'OK',
          latitude: 47.6205, // ~1km away -> too far for 250m check-in
          longitude: -122.3493,
          capturedAt: DateTime(2025, 3, 15),
        ),
      );

      DateTime currentTime = DateTime(2026, 1, 1);
      final GameStateRepository repo = GameStateRepository(
        storageService: storage,
        locationService: fakeGps,
        now: () => currentTime,
      );
      await repo.initialize(fetchWeather: false);

      // 1. Premature quest completion must fail
      expect(repo.completeQuest('quest_full_chain'), 0);

      // 2. Locked objective cannot be mutated or completed
      expect(
        repo.updateObjectiveProgress(
          questId: 'quest_full_chain',
          objectiveId: 'obj_chain_2_timer',
          progress: 1.0,
          status: ObjectiveStatus.completed,
        ),
        isFalse,
      );
      expect(
        repo.getQuestById('quest_full_chain').objectives[1].status,
        ObjectiveStatus.locked,
      );

      // 3. GPS objective cannot be manually bypassed without real GPS verification
      expect(
        repo.updateObjectiveProgress(
          questId: 'quest_full_chain',
          objectiveId: 'obj_chain_1_gps',
          progress: 1.0,
          status: ObjectiveStatus.completed,
        ),
        isFalse,
      );

      // 4. Far GPS check-in logs distance without completing objective 1
      await repo.captureGpsReading(verifyQuestId: 'quest_full_chain');
      expect(
        repo.getQuestById('quest_full_chain').objectives[0].status,
        ObjectiveStatus.inProgress,
      );

      // 5. On-waypoint GPS check-in completes objective 1 AND unlocks objective 2
      fakeGps.resultToReturn = DeviceLocationResult(
        status: DeviceLocationStatus.granted,
        message: 'OK',
        latitude: 47.6145,
        longitude: -122.3382,
        capturedAt: DateTime(2025, 3, 15),
      );
      await repo.captureGpsReading(verifyQuestId: 'quest_full_chain');
      expect(
        repo.getQuestById('quest_full_chain').objectives[0].isCompleted,
        isTrue,
      );
      expect(
        repo.getQuestById('quest_full_chain').objectives[0].isGpsVerified,
        isTrue,
      );
      expect(
        repo.getQuestById('quest_full_chain').objectives[1].status,
        ObjectiveStatus.inProgress,
      );

      // 6. Complete objective 2 -> unlocks journal objective 3
      expect(
        repo.updateObjectiveProgress(
          questId: 'quest_full_chain',
          objectiveId: 'obj_chain_2_timer',
          progress: 1.0,
          status: ObjectiveStatus.completed,
        ),
        isTrue,
      );
      expect(
        repo.getQuestById('quest_full_chain').objectives[2].status,
        ObjectiveStatus.inProgress,
      );

      // 7. Direct updateObjectiveProgress cannot bypass Chronicle entry for journal objective
      expect(
        repo.updateObjectiveProgress(
          questId: 'quest_full_chain',
          objectiveId: 'obj_chain_3_journal',
          progress: 1.0,
          status: ObjectiveStatus.completed,
        ),
        isFalse,
      );

      // 8. Inscribing Chronicle entry completes journal objective 3
      await repo.createChronicleEntry(
        title: 'Trial Complete',
        notes: 'Observed runes after timer completion.',
        questId: 'quest_full_chain',
        questTitle: 'Sanctum Trial',
      );
      expect(
        repo.getQuestById('quest_full_chain').allObjectivesCompleted,
        isTrue,
      );

      // 9. Complete quest -> XP, rubies, unlockedBadgesCount awarded ONCE; idempotent on repeat
      final int xpBefore = repo.playerProfile.totalXp;
      final int badgesBefore = repo.playerProfile.unlockedBadgesCount;
      final int rubiesBefore = repo.playerProfile.rubies;

      expect(repo.completeQuest('quest_full_chain'), 550);
      expect(repo.completeQuest('quest_full_chain'), 0);

      expect(repo.playerProfile.totalXp, xpBefore + 550);
      expect(repo.playerProfile.rubies, rubiesBefore + 15);
      expect(repo.playerProfile.unlockedBadgesCount, badgesBefore + 1);

      final AchievementBadge unlockedBadge = repo.badges.firstWhere(
        (AchievementBadge b) => b.id == 'badge_near_unlock',
      );
      expect(unlockedBadge.isUnlocked, isTrue);
      expect(unlockedBadge.currentProgress, 3);

      // Stage 21/22 idempotency on Whispering Shrine completion
      repo.toggleRequiredArtifact('quest_whispering_shrine', 'req_parchment');
      expect(
        repo.updateObjectiveProgress(
          questId: 'quest_whispering_shrine',
          objectiveId: 'obj_ws_2',
          progress: 1.0,
          remainingSeconds: 0,
          status: ObjectiveStatus.completed,
        ),
        isFalse,
      );
      expect(
        repo.startObjectiveTimer(
          questId: 'quest_whispering_shrine',
          objectiveId: 'obj_ws_2',
        ),
        isTrue,
      );
      currentTime = currentTime.add(const Duration(seconds: 320));
      expect(
        repo.advanceObjectiveTimer(
          questId: 'quest_whispering_shrine',
          objectiveId: 'obj_ws_2',
        ),
        isTrue,
      );
      await repo.createChronicleEntry(
        title: 'Shrine Note',
        notes: 'Journal note for Whispering Shrine.',
        questId: 'quest_whispering_shrine',
        questTitle: 'Whispering Shrine Expedition',
      );
      expect(repo.completeQuest('quest_whispering_shrine'), 350);
      expect(repo.completeQuest('quest_whispering_shrine'), 0);
      expect(
        repo.stages.firstWhere((StageNode s) => s.stageNumber == 22).status,
        StageStatus.active,
      );

      repo.dispose();
    });

    test(
      'a timed objective cannot be completed before elapsed timer expiry',
      () {
        DateTime currentTime = DateTime(2026, 1, 1);
        final GameStateRepository repo = GameStateRepository(
          now: () => currentTime,
        );
        addTearDown(repo.dispose);
        const String questId = 'quest_whispering_shrine';
        const String objectiveId = 'obj_ws_2';

        expect(
          repo.updateObjectiveProgress(
            questId: questId,
            objectiveId: objectiveId,
            progress: 1.0,
            remainingSeconds: 0,
            status: ObjectiveStatus.completed,
          ),
          isFalse,
        );
        expect(
          repo.startObjectiveTimer(questId: questId, objectiveId: objectiveId),
          isTrue,
        );

        currentTime = currentTime.add(const Duration(seconds: 319));
        expect(
          repo.advanceObjectiveTimer(
            questId: questId,
            objectiveId: objectiveId,
          ),
          isTrue,
        );
        expect(repo.getQuestById(questId).objectives[1].remainingSeconds, 1);
        expect(
          repo.updateObjectiveProgress(
            questId: questId,
            objectiveId: objectiveId,
            progress: 1.0,
            remainingSeconds: 0,
            status: ObjectiveStatus.completed,
          ),
          isFalse,
        );

        currentTime = currentTime.add(const Duration(seconds: 1));
        expect(
          repo.advanceObjectiveTimer(
            questId: questId,
            objectiveId: objectiveId,
          ),
          isTrue,
        );
        final FieldObjective completedObjective = repo
            .getQuestById(questId)
            .objectives[1];
        expect(completedObjective.status, ObjectiveStatus.completed);
        expect(completedObjective.remainingSeconds, 0);
      },
    );
  });

  group('Deletion persistence rollback', () {
    test(
      'failed quest deletion rolls back and only succeeds after saving',
      () async {
        final _FakeControlledStorageService storage =
            _FakeControlledStorageService();
        final GameStateRepository repo = GameStateRepository(
          storageService: storage,
        );
        addTearDown(repo.dispose);
        await repo.initialize(fetchWeather: false);

        final Quest quest = await repo.createQuest(
          title: 'Persistence Test Quest',
          locationName: 'Cedar Overlook',
          description: 'A test quest for deletion persistence.',
          durationMinutes: 20,
          xpReward: 100,
          bonusReward: 'Test Seal',
          category: QuestCategory.wilderness,
          difficulty: QuestDifficulty.moderate,
          primaryObjectiveTitle: 'Walk to the overlook',
        );
        storage.failNextSaves = 1;

        await expectLater(
          repo.deleteQuest(quest.id),
          throwsA(isA<StorageException>()),
        );
        expect(
          repo.quests.any((Quest current) => current.id == quest.id),
          isTrue,
        );
        expect(
          storage.storedSnapshot!.quests.any(
            (Quest current) => current.id == quest.id,
          ),
          isTrue,
        );

        expect(await repo.deleteQuest(quest.id), isTrue);
        expect(
          repo.quests.any((Quest current) => current.id == quest.id),
          isFalse,
        );
        expect(
          storage.storedSnapshot!.quests.any(
            (Quest current) => current.id == quest.id,
          ),
          isFalse,
        );
      },
    );

    test(
      'failed Chronicle deletion rolls back and only succeeds after saving',
      () async {
        final _FakeControlledStorageService storage =
            _FakeControlledStorageService();
        final GameStateRepository repo = GameStateRepository(
          storageService: storage,
        );
        addTearDown(repo.dispose);
        await repo.initialize(fetchWeather: false);

        final ChronicleEntry entry = await repo.createChronicleEntry(
          title: 'Persistence Test Entry',
          notes: 'A test entry for deletion persistence.',
          attachLastGps: false,
        );
        storage.failNextSaves = 1;

        await expectLater(
          repo.deleteChronicleEntry(entry.id),
          throwsA(isA<StorageException>()),
        );
        expect(
          repo.chronicleEntries.any(
            (ChronicleEntry current) => current.id == entry.id,
          ),
          isTrue,
        );
        expect(
          storage.storedSnapshot!.chronicleEntries.any(
            (ChronicleEntry current) => current.id == entry.id,
          ),
          isTrue,
        );

        expect(await repo.deleteChronicleEntry(entry.id), isTrue);
        expect(
          repo.chronicleEntries.any(
            (ChronicleEntry current) => current.id == entry.id,
          ),
          isFalse,
        );
        expect(
          storage.storedSnapshot!.chronicleEntries.any(
            (ChronicleEntry current) => current.id == entry.id,
          ),
          isFalse,
        );
      },
    );
  });

  group('RealmWeatherApiService & Repository Network Handling', () {
    test(
      'parses valid Open-Meteo JSON and rejects NaN telemetry safely',
      () async {
        final MockClient client = MockClient((http.Request request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'latitude': 47.61,
              'longitude': -122.33,
              'current': <String, dynamic>{
                'temperature_2m': 14.4,
                'wind_speed_10m': 9.2,
                'weather_code': 61,
                'is_day': 0,
              },
            }),
            200,
          );
        });

        final RealmWeatherApiService service = RealmWeatherApiService(
          client: client,
        );
        final RealmWeather weather = await service.fetchCurrentWeather();

        expect(weather.temperatureCelsius, closeTo(14.4, 0.01));
        expect(weather.windSpeedKmh, closeTo(9.2, 0.01));
        expect(weather.conditionTitle, 'Emerald Drizzle');
        expect(weather.isDay, isFalse);

        // Invalid string field throws FormatException instead of TypeError
        expect(
          () => RealmWeather.fromOpenMeteoJson(<String, dynamic>{
            'current': <String, dynamic>{
              'temperature_2m': 'bad',
              'wind_speed_10m': 5.0,
              'weather_code': 0,
            },
          }, regionLabel: 'Test'),
          throwsFormatException,
        );
      },
    );

    test(
      'retains previous valid weather on failed refresh and recovers on retry',
      () async {
        int callCount = 0;
        final MockClient client = MockClient((_) async {
          callCount += 1;
          if (callCount == 1) {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'latitude': 47.61,
                'longitude': -122.33,
                'current': <String, dynamic>{
                  'temperature_2m': 16.0,
                  'wind_speed_10m': 7.5,
                  'weather_code': 0,
                  'is_day': 1,
                },
              }),
              200,
            );
          }
          if (callCount == 2) {
            return http.Response('Service Unavailable', 503);
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'latitude': 47.61,
              'longitude': -122.33,
              'current': <String, dynamic>{
                'temperature_2m': 19.5,
                'wind_speed_10m': 11.0,
                'weather_code': 2,
                'is_day': 1,
              },
            }),
            200,
          );
        });

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final SharedPreferences prefs = await SharedPreferences.getInstance();
        final GameStateRepository repo = GameStateRepository(
          storageService: SharedPreferencesLocalStorageService(
            preferences: prefs,
          ),
          weatherService: RealmWeatherApiService(client: client),
        );
        await repo.initialize(fetchWeather: false);

        // 1. Successful fetch
        await repo.refreshRealmWeather();
        expect(repo.weatherError, isNull);
        expect(repo.realmWeather?.temperatureCelsius, closeTo(16.0, 0.01));

        // 2. Failed refresh retains previous valid weather!
        await repo.refreshRealmWeather(forceRefresh: true);
        expect(repo.weatherError, isNotNull);
        expect(repo.realmWeather?.temperatureCelsius, closeTo(16.0, 0.01));

        // 3. Retry succeeds and clears weatherError
        await repo.refreshRealmWeather(forceRefresh: true);
        expect(repo.weatherError, isNull);
        expect(repo.realmWeather?.temperatureCelsius, closeTo(19.5, 0.01));
        repo.dispose();
      },
    );

    test('throws WeatherApiException on HTTP 500, empty, invalid JSON, offline, and timeout', () async {
      final RealmWeatherApiService serverErr = RealmWeatherApiService(
        client: MockClient(
          (_) async => http.Response('Internal Server Error', 500),
        ),
      );
      expect(
        () => serverErr.fetchCurrentWeather(),
        throwsA(isA<WeatherApiException>()),
      );

      final RealmWeatherApiService emptyService = RealmWeatherApiService(
        client: MockClient((_) async => http.Response('', 200)),
      );
      expect(
        () => emptyService.fetchCurrentWeather(),
        throwsA(isA<WeatherApiException>()),
      );

      final RealmWeatherApiService malformedService = RealmWeatherApiService(
        client: MockClient((_) async => http.Response('{not valid json', 200)),
      );
      expect(
        () => malformedService.fetchCurrentWeather(),
        throwsA(isA<WeatherApiException>()),
      );

      final RealmWeatherApiService offlineService = RealmWeatherApiService(
        client: MockClient((_) async => throw http.ClientException('Offline')),
      );
      expect(
        () => offlineService.fetchCurrentWeather(),
        throwsA(isA<WeatherApiException>()),
      );

      final RealmWeatherApiService timeoutService = RealmWeatherApiService(
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return http.Response('{}', 200);
        }),
        timeout: const Duration(milliseconds: 20),
      );
      expect(
        () => timeoutService.fetchCurrentWeather(),
        throwsA(isA<WeatherApiException>()),
      );
    });
  });

  group('Device Location Integration, Permissions, Failures & Concurrency', () {
    test('handles serviceDisabled, denied, deniedForever, invalid coords, plugin exception, timeout, and concurrent coalescing', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final _FakeLocationService fakeLocation = _FakeLocationService(
        const DeviceLocationResult(
          status: DeviceLocationStatus.serviceDisabled,
          message: 'GPS disabled',
        ),
      );

      final GameStateRepository repository = GameStateRepository(
        storageService: SharedPreferencesLocalStorageService(
          preferences: prefs,
        ),
        locationService: fakeLocation,
      );
      await repository.initialize(fetchWeather: false);

      // 1. Service disabled
      final DeviceLocationResult disabled = await repository
          .captureGpsReading();
      expect(disabled.isSuccess, isFalse);
      expect(disabled.status, DeviceLocationStatus.serviceDisabled);
      expect(disabled.needsSettingsAction, isTrue);

      // 2. Denied
      fakeLocation.resultToReturn = const DeviceLocationResult(
        status: DeviceLocationStatus.denied,
        message: 'Denied',
      );
      final DeviceLocationResult denied = await repository.captureGpsReading();
      expect(denied.isSuccess, isFalse);
      expect(denied.needsSettingsAction, isFalse);

      // 3. Denied forever -> openLocationSettings works
      fakeLocation.resultToReturn = const DeviceLocationResult(
        status: DeviceLocationStatus.deniedForever,
        message: 'Permanently denied',
      );
      final DeviceLocationResult deniedForever = await repository
          .captureGpsReading();
      expect(deniedForever.needsSettingsAction, isTrue);
      await repository.openLocationSettings();
      expect(fakeLocation.openedSettings, isTrue);

      // 4. Invalid coordinates rejected safely
      fakeLocation.resultToReturn = const DeviceLocationResult(
        status: DeviceLocationStatus.granted,
        message: 'Bad coords',
        latitude: 95.0,
        longitude: 200.0,
      );
      final DeviceLocationResult invalidCoords = await repository
          .captureGpsReading();
      expect(invalidCoords.isSuccess, isFalse);
      expect(invalidCoords.status, DeviceLocationStatus.error);

      // 5. Timeout status handled safely
      fakeLocation.resultToReturn = const DeviceLocationResult(
        status: DeviceLocationStatus.error,
        message: 'GPS timeout',
      );
      final DeviceLocationResult timedOut = await repository
          .captureGpsReading();
      expect(timedOut.isSuccess, isFalse);
      expect(timedOut.status, DeviceLocationStatus.error);

      // 6. Plugin exception caught without crashing
      fakeLocation.throwOnLookup = true;
      final DeviceLocationResult crashed = await repository.captureGpsReading();
      expect(crashed.isSuccess, isFalse);
      expect(crashed.status, DeviceLocationStatus.error);
      fakeLocation.throwOnLookup = false;

      // 7. Concurrent requests coalesce into a single plugin lookup
      fakeLocation.lookupCalls = 0;
      fakeLocation.delay = const Duration(milliseconds: 25);
      fakeLocation.resultToReturn = DeviceLocationResult(
        status: DeviceLocationStatus.granted,
        message: 'OK',
        latitude: 47.6146,
        longitude: -122.3381,
        accuracyMeters: 5.0,
        capturedAt: DateTime(2025, 3, 15),
      );
      final List<DeviceLocationResult>
      concurrentResults = await Future.wait(<Future<DeviceLocationResult>>[
        repository.captureGpsReading(verifyQuestId: 'quest_whispering_shrine'),
        repository.captureGpsReading(verifyQuestId: 'quest_whispering_shrine'),
        repository.captureGpsReading(verifyQuestId: 'quest_whispering_shrine'),
      ]);
      expect(fakeLocation.lookupCalls, 1);
      expect(concurrentResults.every((r) => r.isSuccess), isTrue);

      final Quest nearQuest = repository.getQuestById(
        'quest_whispering_shrine',
      );
      expect(repository.isWithinQuestWaypoint(nearQuest), isTrue);
      expect(nearQuest.objectives.first.subtitle, contains('GPS Verified'));

      repository.dispose();
    });
  });
}
