import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidequest/core/config/api_config.dart';
import 'package:sidequest/core/data/game_state_repository.dart';
import 'package:sidequest/core/data/mock_data.dart';
import 'package:sidequest/core/models/achievement_badge.dart';
import 'package:sidequest/core/models/device_location_result.dart';
import 'package:sidequest/core/models/field_objective.dart';
import 'package:sidequest/core/models/player_profile.dart';
import 'package:sidequest/core/models/quest.dart';
import 'package:sidequest/core/models/realm_weather.dart';
import 'package:sidequest/core/models/required_artifact.dart';
import 'package:sidequest/core/models/stage_node.dart';
import 'package:sidequest/core/services/local_storage_service.dart';
import 'package:sidequest/core/services/location_service.dart';
import 'package:sidequest/core/services/realm_weather_api_service.dart';

class _InMemoryStorage implements LocalStorageService {
  PersistedGameSnapshot? saved;

  @override
  Future<void> clearSnapshot() async {
    saved = null;
  }

  @override
  Future<PersistedGameSnapshot?> loadSnapshot() async => saved;

  @override
  Future<void> saveSnapshot(PersistedGameSnapshot snapshot) async {
    saved = snapshot;
  }
}

class _StubLocationService implements LocationService {
  _StubLocationService(this.result);

  DeviceLocationResult result;

  @override
  double distanceBetweenMeters({
    required double startLatitude,
    required double startLongitude,
    required double endLatitude,
    required double endLongitude,
  }) {
    final double dLat = (endLatitude - startLatitude).abs() * 111320;
    final double dLng = (endLongitude - startLongitude).abs() * 111320;
    return dLat + dLng;
  }

  @override
  Future<DeviceLocationResult> getCurrentLocation() async => result;

  @override
  Future<bool> openPermissionSettings() async => true;
}

void _completeTimedObjective(
  GameStateRepository repository,
  String questId,
  FieldObjective objective,
  void Function(Duration duration) elapse,
) {
  expect(
    repository.startObjectiveTimer(questId: questId, objectiveId: objective.id),
    isTrue,
  );
  elapse(Duration(seconds: objective.remainingSeconds));
  expect(
    repository.advanceObjectiveTimer(
      questId: questId,
      objectiveId: objective.id,
    ),
    isTrue,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Reward Integrity, Badges, & Streaks', () {
    test(
      'badge counts match actual badge collection on seed initialization',
      () {
        final GameStateRepository repo = GameStateRepository();
        addTearDown(repo.dispose);

        expect(repo.playerProfile.totalBadgesCount, repo.badges.length);
        expect(
          repo.playerProfile.unlockedBadgesCount,
          repo.badges.where((b) => b.isUnlocked).length,
        );
      },
    );

    test(
      'completing multiple quests on the same day keeps streak constant',
      () async {
        DateTime fakeNow = DateTime(2026, 12, 24, 9, 0);
        final _InMemoryStorage storage = _InMemoryStorage();
        final GameStateRepository repo = GameStateRepository(
          storageService: storage,
          now: () => fakeNow,
        );
        addTearDown(repo.dispose);
        await repo.initialize(fetchWeather: false);

        final int initialStreak = repo.playerProfile.streakDays;

        Future<void> completeCustomQuest(String label) async {
          final Quest quest = await repo.createQuest(
            title: 'Streak Quest $label',
            locationName: 'Grove Trail',
            description: 'Non-GPS test quest for calendar streak verification.',
            primaryObjectiveTitle: 'Complete mindful observation $label',
            durationMinutes: 10,
            xpReward: 120,
            bonusReward: 'Seal',
            category: QuestCategory.wilderness,
            difficulty: QuestDifficulty.gentle,
          );
          for (final FieldObjective obj
              in repo.getQuestById(quest.id).objectives) {
            if (obj.isCompleted) continue;
            if (obj.isJournalObjective) {
              await repo.createChronicleEntry(
                title: 'Note $label',
                notes: 'Entry $label',
                questId: quest.id,
                questTitle: quest.title,
              );
            } else if (obj.remainingSeconds > 0) {
              _completeTimedObjective(
                repo,
                quest.id,
                obj,
                (Duration duration) => fakeNow = fakeNow.add(duration),
              );
            } else {
              repo.updateObjectiveProgress(
                questId: quest.id,
                objectiveId: obj.id,
                progress: 1.0,
                status: ObjectiveStatus.completed,
              );
            }
          }
          expect(repo.completeQuest(quest.id), greaterThan(0));
        }

        await completeCustomQuest('A');
        expect(repo.playerProfile.streakDays, initialStreak + 1);

        // Second quest on same day must NOT increment streak again.
        fakeNow = DateTime(2026, 12, 24, 15, 0);
        await completeCustomQuest('B');
        expect(repo.playerProfile.streakDays, initialStreak + 1);

        // Next calendar day increments streak by 1.
        fakeNow = DateTime(2026, 12, 25, 10, 0);
        await completeCustomQuest('C');
        expect(repo.playerProfile.streakDays, initialStreak + 2);
      },
    );

    test(
      'claimed quest rewards stay blocked after repository reload',
      () async {
        final _InMemoryStorage storage = _InMemoryStorage();
        DateTime fakeNow = DateTime(2026, 12, 24, 9, 0);
        final GameStateRepository repo1 = GameStateRepository(
          storageService: storage,
          now: () => fakeNow,
        );
        await repo1.initialize(fetchWeather: false);

        const String qid = 'quest_whispering_shrine';
        final Quest quest = repo1.getQuestById(qid);
        for (final RequiredArtifact art in quest.requiredArtifacts) {
          if (!art.isEquipped) repo1.toggleRequiredArtifact(qid, art.id);
        }
        for (final FieldObjective obj in quest.objectives) {
          if (obj.isCompleted) continue;
          if (obj.isJournalObjective) {
            await repo1.createChronicleEntry(
              title: 'Reload Test',
              notes: 'Verify reward ledger survives reload.',
              questId: qid,
              questTitle: quest.title,
            );
          } else if (obj.remainingSeconds > 0) {
            _completeTimedObjective(
              repo1,
              qid,
              obj,
              (Duration duration) => fakeNow = fakeNow.add(duration),
            );
          } else {
            repo1.updateObjectiveProgress(
              questId: qid,
              objectiveId: obj.id,
              progress: 1.0,
              status: ObjectiveStatus.completed,
            );
          }
        }
        expect(repo1.completeQuest(qid), greaterThan(0));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        repo1.dispose();

        // Reload into a brand-new repository from persisted snapshot.
        final GameStateRepository repo2 = GameStateRepository(
          storageService: storage,
          now: () => fakeNow,
        );
        addTearDown(repo2.dispose);
        await repo2.initialize(fetchWeather: false);
        expect(repo2.isQuestRewardClaimed(qid), isTrue);
        expect(repo2.completeQuest(qid), 0);
      },
    );

    test('activeQuests matches activeQuestsCount after completion', () async {
      DateTime fakeNow = DateTime(2026, 12, 24, 9, 0);
      final GameStateRepository repo = GameStateRepository(
        storageService: _InMemoryStorage(),
        now: () => fakeNow,
      );
      addTearDown(repo.dispose);
      await repo.initialize(fetchWeather: false);
      expect(repo.activeQuests.length, repo.activeQuestsCount);

      final Quest q = repo.getQuestById('quest_whispering_shrine');
      for (final RequiredArtifact art in q.requiredArtifacts) {
        if (!art.isEquipped) repo.toggleRequiredArtifact(q.id, art.id);
      }
      for (final FieldObjective obj in q.objectives) {
        if (obj.isCompleted) continue;
        if (obj.isJournalObjective) {
          await repo.createChronicleEntry(
            title: 'Log',
            notes: 'Done',
            questId: q.id,
            questTitle: q.title,
          );
        } else if (obj.remainingSeconds > 0) {
          _completeTimedObjective(
            repo,
            q.id,
            obj,
            (Duration duration) => fakeNow = fakeNow.add(duration),
          );
        } else {
          repo.updateObjectiveProgress(
            questId: q.id,
            objectiveId: obj.id,
            progress: 1.0,
            status: ObjectiveStatus.completed,
          );
        }
      }
      repo.completeQuest(q.id);
      expect(repo.activeQuests.length, repo.activeQuestsCount);
      expect(repo.completedQuests.any((Quest item) => item.id == q.id), isTrue);
    });
  });

  group('Strict GPS Verification & Objective Classification', () {
    test(
      'custom quest title containing "Reach" is not wrongly classified as GPS',
      () {
        const FieldObjective objective = FieldObjective(
          id: 'obj_custom',
          title: 'Reach out to a hiking buddy',
          subtitle: 'Send a quick check-in message',
          status: ObjectiveStatus.inProgress,
          progress: 0.2,
        );
        expect(objective.requiresGpsVerification, isFalse);
      },
    );

    test(
      'missing target coordinates never pass GPS waypoint verification',
      () async {
        final _StubLocationService gps = _StubLocationService(
          DeviceLocationResult(
            status: DeviceLocationStatus.granted,
            message: 'OK',
            latitude: 47.6100,
            longitude: -122.3300,
            accuracyMeters: 12.0,
            capturedAt: DateTime(2026, 12, 24),
          ),
        );
        final GameStateRepository repo = GameStateRepository(
          locationService: gps,
          storageService: _InMemoryStorage(),
        );
        addTearDown(repo.dispose);
        await repo.initialize(fetchWeather: false);

        final Quest created = await repo.createQuest(
          title: 'No Coords Waypoint',
          locationName: 'Unknown Clearing',
          description: 'Testing strict GPS rejection',
          primaryObjectiveTitle: '[GPS] Check in at beacon',
          durationMinutes: 15,
          xpReward: 100,
          bonusReward: 'Rune',
          category: QuestCategory.wilderness,
          difficulty: QuestDifficulty.moderate,
        );

        // Force explicit GPS objective flag with no coordinates.
        expect(created.hasTargetCoordinates, isFalse);
        await repo.captureGpsReading(verifyQuestId: created.id);
        expect(repo.isWithinQuestWaypoint(created), isFalse);
      },
    );
  });

  group('Open-Meteo Weather API Validation & Caching', () {
    test('rejects invalid coordinates before sending request', () async {
      final RealmWeatherApiService service = RealmWeatherApiService(
        client: MockClient((_) async => http.Response('{}', 200)),
      );
      addTearDown(service.dispose);

      expect(
        () => service.fetchCurrentWeather(latitude: 120.0, longitude: 0.0),
        throwsA(isA<WeatherApiException>()),
      );
    });

    test('caches identical coordinate responses inside TTL window', () async {
      int callCount = 0;
      final DateTime now = DateTime(2026, 12, 24, 12, 0);
      final RealmWeatherApiService service = RealmWeatherApiService(
        now: () => now,
        client: MockClient((_) async {
          callCount += 1;
          return http.Response(
            jsonEncode(<String, dynamic>{
              'latitude': ApiConfig.defaultLatitude,
              'longitude': ApiConfig.defaultLongitude,
              'current': <String, dynamic>{
                'temperature_2m': 14.2,
                'wind_speed_10m': 9.1,
                'weather_code': 2,
                'is_day': 1,
              },
            }),
            200,
          );
        }),
      );
      addTearDown(service.dispose);

      await service.fetchCurrentWeather();
      await service.fetchCurrentWeather();
      expect(callCount, 1);

      await service.fetchCurrentWeather(forceRefresh: true);
      expect(callCount, 2);
    });

    test(
      'rejects missing coordinates instead of falling back to Null Island',
      () {
        expect(
          () => RealmWeather.fromOpenMeteoJson(<String, dynamic>{
            'current': <String, dynamic>{
              'temperature_2m': 15,
              'wind_speed_10m': 5,
              'weather_code': 0,
              'is_day': 1,
            },
          }, regionLabel: 'Test'),
          throwsA(isA<FormatException>()),
        );
      },
    );
  });

  group('Schema Migration & Class Rank Ladder', () {
    test('migrates legacy v2 snapshot and synchronizes badge counts & reward ledger', () {
      final Map<String, dynamic> legacyV2 = <String, dynamic>{
        'version': 2,
        'playerProfile': <String, dynamic>{
          'id': 'hero_kaelen_01',
          'name': 'Kaelen',
          'level': 12,
          'currentXp': 300,
          'requiredXp': 900,
          'unlockedBadgesCount': 16,
          'totalBadgesCount': 32,
        },
        'quests': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'q_done',
            'title': 'Completed Quest',
            'isAccepted': true,
            'isCompleted': true,
            'objectives': <Map<String, dynamic>>[],
          },
        ],
        'badges': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'b1', 'title': 'One', 'isUnlocked': true},
          <String, dynamic>{'id': 'b2', 'title': 'Two', 'isUnlocked': false},
        ],
        'stages': <Map<String, dynamic>>[
          <String, dynamic>{'stageNumber': 21, 'title': 'Whispering Grove'},
        ],
        'equipment': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'eq1', 'name': 'Lantern'},
        ],
      };

      final PersistedGameSnapshot migrated = PersistedGameSnapshot.fromJson(
        legacyV2,
      );

      expect(
        migrated.schemaVersion,
        PersistedGameSnapshot.currentSchemaVersion,
      );
      expect(migrated.claimedRewardQuestIds.contains('q_done'), isTrue);
      expect(migrated.awardedBadgeIds.contains('b1'), isTrue);
      expect(migrated.playerProfile.unlockedBadgesCount, 1);
      expect(migrated.playerProfile.totalBadgesCount, 2);
      expect(migrated.hasRecoveryWarnings, isTrue);
    });

    test(
      'PlayerProfile progression footer reflects canonical rank milestones',
      () {
        const PlayerProfile lv12 = PlayerProfile(
          id: 'h1',
          name: 'Kaelen',
          mapAlias: 'Fox',
          classTitle: 'Mystic Scout',
          nextClassTitle: 'Arch-Seeker',
          currentChapter: 'CH3',
          level: 12,
          currentXp: 450,
          requiredXp: 900,
          totalXp: 5000,
          completedQuestsCount: 10,
          streakDays: 3,
          unlockedBadgesCount: 4,
          totalBadgesCount: 6,
          rubies: 100,
          energy: 1000,
        );
        expect(lv12.progressionFooterLabel, contains('Unlocks Arch-Seeker'));

        final PlayerProfile lv25 = lv12.copyWith(
          level: 25,
          classTitle: PlayerProfile.classTitleForLevel(25),
        );
        expect(lv25.progressionFooterLabel, contains('Master Rank'));
      },
    );

    test('StageNode unlocks subsequent stage once completed', () async {
      final GameStateRepository repo = GameStateRepository();
      addTearDown(repo.dispose);
      repo.updateStageStatus(21, StageStatus.completed);
      final StageNode stage22 = repo.stages.firstWhere(
        (StageNode s) => s.stageNumber == 22,
      );
      expect(stage22.status, StageStatus.active);
    });

    test('every seed stage has a unique linkedQuestId consistent with status', () {
      final GameStateRepository repo = GameStateRepository();
      addTearDown(repo.dispose);

      final Set<String> seenIds = <String>{};
      for (final StageNode stage in repo.stages) {
        expect(
          seenIds.add(stage.linkedQuestId),
          isTrue,
          reason:
              'Duplicate linkedQuestId "${stage.linkedQuestId}" on Stage ${stage.stageNumber}',
        );
        final Quest linked = repo.quests.firstWhere(
          (Quest q) => q.id == stage.linkedQuestId,
        );
        if (stage.status == StageStatus.completed) {
          expect(
            linked.isCompleted,
            isTrue,
            reason:
                'Completed Stage ${stage.stageNumber} links to incomplete quest ${linked.id}',
          );
        }
      }
    });

    test('legacy objective subtitle "Requires GPS verification" stays GPS-enforced', () {
      const FieldObjective obj = FieldObjective(
        id: 'obj_legacy_gps',
        title: 'Reach the Test Shrine waypoint',
        subtitle: 'Requires GPS verification',
        status: ObjectiveStatus.inProgress,
        progress: 0.25,
      );
      expect(obj.requiresGpsVerification, isTrue);
    });

    test('unrecognized JSON schema object is backed up before throwing StorageException', () async {
      const String bogusPayload = '{"unrelated": true}';
      SharedPreferences.setMockInitialValues(<String, Object>{
        SharedPreferencesLocalStorageService.snapshotKey: bogusPayload,
      });
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final SharedPreferencesLocalStorageService storage =
          SharedPreferencesLocalStorageService(preferences: prefs);

      await expectLater(
        storage.loadSnapshot(),
        throwsA(isA<StorageException>()),
      );
      expect(
        prefs.getString(
          SharedPreferencesLocalStorageService.corruptedBackupKey,
        ),
        bogusPayload,
      );
    });

    test('badge XP bonus is awarded at most once and persisted in awardedBadgeIds across reload', () async {
      final _InMemoryStorage storage = _InMemoryStorage()
        ..saved = PersistedGameSnapshot(
          playerProfile: MockData.initialPlayerProfile,
          quests: MockData.initialQuests,
          stages: MockData.initialStages,
          equipment: MockData.initialEquipment,
          badges: <AchievementBadge>[
            ...MockData.initialBadges,
            const AchievementBadge(
              id: 'badge_one_shot_test',
              title: 'One-Shot Explorer',
              description: 'Complete one quest to unlock',
              loreDetails: 'Verifies badge XP bonus is only paid once.',
              category: BadgeCategory.mastery,
              xpBonus: 250,
              icon: Icons.star_rounded,
              isUnlocked: false,
              currentProgress: 0,
              targetProgress: 1,
            ),
          ],
          chronicleEntries: MockData.initialChronicleEntries,
          manaWellHarvested: false,
          selectedStageNumber: 21,
        );
      DateTime fakeNow = DateTime(2026, 12, 24, 9, 0);
      final GameStateRepository repo1 = GameStateRepository(
        storageService: storage,
        now: () => fakeNow,
      );
      await repo1.initialize(fetchWeather: false);
      final int xpStart = repo1.playerProfile.totalXp;

      final Quest customA = await repo1.createQuest(
        title: 'Badge Unlock Quest A',
        locationName: 'North Cairn',
        description: 'Triggers one-shot badge unlock.',
        primaryObjectiveTitle: 'Observe the cairn',
        durationMinutes: 10,
        xpReward: 100,
        bonusReward: 'Seal',
        category: QuestCategory.wilderness,
        difficulty: QuestDifficulty.gentle,
      );
      for (final FieldObjective obj
          in repo1.getQuestById(customA.id).objectives) {
        if (obj.isCompleted) continue;
        if (obj.isJournalObjective) {
          await repo1.createChronicleEntry(
            title: 'Badge Log A',
            notes: 'Notes A',
            questId: customA.id,
            questTitle: customA.title,
          );
        } else if (obj.remainingSeconds > 0) {
          _completeTimedObjective(
            repo1,
            customA.id,
            obj,
            (Duration duration) => fakeNow = fakeNow.add(duration),
          );
        } else {
          repo1.updateObjectiveProgress(
            questId: customA.id,
            objectiveId: obj.id,
            progress: 1.0,
            status: ObjectiveStatus.completed,
          );
        }
      }
      expect(
        repo1.completeQuest(customA.id),
        350,
      ); // 100 quest + 250 badge bonus
      expect(repo1.playerProfile.totalXp, xpStart + 350);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        storage.saved!.awardedBadgeIds.contains('badge_one_shot_test'),
        isTrue,
      );
      repo1.dispose();

      // Reload and complete another quest -> badge bonus must NOT be awarded again.
      final GameStateRepository repo2 = GameStateRepository(
        storageService: storage,
        now: () => fakeNow,
      );
      addTearDown(repo2.dispose);
      await repo2.initialize(fetchWeather: false);
      final int xpAfterReload = repo2.playerProfile.totalXp;

      final Quest customB = await repo2.createQuest(
        title: 'Badge Repeat Quest B',
        locationName: 'South Cairn',
        description: 'Ensures unlocked badge bonus never repeats.',
        primaryObjectiveTitle: 'Observe the south cairn',
        durationMinutes: 10,
        xpReward: 100,
        bonusReward: 'Seal',
        category: QuestCategory.wilderness,
        difficulty: QuestDifficulty.gentle,
      );
      for (final FieldObjective obj
          in repo2.getQuestById(customB.id).objectives) {
        if (obj.isCompleted) continue;
        if (obj.isJournalObjective) {
          await repo2.createChronicleEntry(
            title: 'Badge Log B',
            notes: 'Notes B',
            questId: customB.id,
            questTitle: customB.title,
          );
        } else if (obj.remainingSeconds > 0) {
          _completeTimedObjective(
            repo2,
            customB.id,
            obj,
            (Duration duration) => fakeNow = fakeNow.add(duration),
          );
        } else {
          repo2.updateObjectiveProgress(
            questId: customB.id,
            objectiveId: obj.id,
            progress: 1.0,
            status: ObjectiveStatus.completed,
          );
        }
      }
      expect(
        repo2.completeQuest(customB.id),
        100,
      ); // quest XP only, zero badge bonus
      expect(repo2.playerProfile.totalXp, xpAfterReload + 100);
    });
  });
}
