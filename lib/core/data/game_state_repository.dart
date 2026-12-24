import 'dart:async';

import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/achievement_badge.dart';
import '../models/chronicle_entry.dart';
import '../models/device_location_result.dart';
import '../models/equipment_item.dart';
import '../models/field_objective.dart';
import '../models/player_profile.dart';
import '../models/quest.dart';
import '../models/realm_notification.dart';
import '../models/realm_weather.dart';
import '../models/required_artifact.dart';
import '../models/stage_node.dart';
import '../services/local_storage_service.dart';
import '../services/location_service.dart';
import '../services/realm_weather_api_service.dart';
import 'mock_data.dart';

class _ObjectiveTimerSession {
  const _ObjectiveTimerSession({
    required this.startedAt,
    required this.initialRemainingSeconds,
    required this.initialProgress,
  });

  final DateTime startedAt;
  final int initialRemainingSeconds;
  final double initialProgress;
}

/// Shared application state repository using Flutter's native [ChangeNotifier]
/// and [ValueNotifier].
///
/// Centralizes state across Adventure Map, Quest Discovery, Quest Portal, and
/// Hero's Journey, while coordinating local JSON persistence, Open-Meteo live
/// realm weather requests, and device GPS location checks.
class GameStateRepository extends ChangeNotifier {
  GameStateRepository({
    LocalStorageService? storageService,
    RealmWeatherApiService? weatherService,
    LocationService? locationService,
    DateTime Function()? now,
  }) : _storageService =
           storageService ?? SharedPreferencesLocalStorageService(),
       _weatherService = weatherService ?? RealmWeatherApiService(),
       _locationService = locationService ?? const GeolocatorLocationService(),
       _ownsWeatherService = weatherService == null,
       _now = now ?? DateTime.now,
       _playerProfile = MockData.initialPlayerProfile,
       _quests = List<Quest>.of(MockData.initialQuests),
       _stages = List<StageNode>.of(MockData.initialStages),
       _equipment = List<EquipmentItem>.of(MockData.initialEquipment),
       _badges = List<AchievementBadge>.of(MockData.initialBadges),
       _chronicleEntries = List<ChronicleEntry>.of(
         MockData.initialChronicleEntries,
       ),
       _claimedRewardQuestIds = MockData.initialQuests
           .where((Quest q) => q.isCompleted)
           .map((Quest q) => q.id)
           .toSet(),
       _awardedBadgeIds = MockData.initialBadges
           .where((AchievementBadge b) => b.isUnlocked)
           .map((AchievementBadge b) => b.id)
           .toSet(),
       selectedTabNotifier = ValueNotifier<int>(0),
       selectedStageNumberNotifier = ValueNotifier<int>(21),
       searchQueryNotifier = ValueNotifier<String>(''),
       selectedQuestCategoryNotifier = ValueNotifier<QuestCategory>(
         QuestCategory.all,
       ),
       selectedBadgeCategoryNotifier = ValueNotifier<BadgeCategory>(
         BadgeCategory.all,
       );

  final LocalStorageService _storageService;
  final RealmWeatherApiService _weatherService;
  final LocationService _locationService;
  final bool _ownsWeatherService;
  final DateTime Function() _now;

  PlayerProfile _playerProfile;
  List<Quest> _quests;
  List<StageNode> _stages;
  List<EquipmentItem> _equipment;
  List<AchievementBadge> _badges;
  List<ChronicleEntry> _chronicleEntries;
  Set<String> _claimedRewardQuestIds;
  Set<String> _awardedBadgeIds;
  final Map<String, _ObjectiveTimerSession> _objectiveTimerSessions =
      <String, _ObjectiveTimerSession>{};
  bool _manaWellHarvested = false;
  List<AchievementBadge> _lastUnlockedBadges = const <AchievementBadge>[];
  int _lastBadgeXpBonusAwarded = 0;

  static const double waypointProximityMeters = 250.0;

  // Phase 2/3 async loading / error / network / GPS states
  bool _isInitializing = false;
  bool _isInitialized = false;
  Future<void>? _initFuture;
  String? _storageError;
  List<String> _recoveryWarnings = const <String>[];
  bool _isLoadingWeather = false;
  String? _weatherError;
  RealmWeather? _realmWeather;
  bool _isFetchingLocation = false;
  DeviceLocationResult? _lastLocationResult;
  Future<DeviceLocationResult>? _activeLocationFuture;
  Future<void> _persistChain = Future<void>.value();
  Timer? _persistDebounceTimer;

  /// Reactive notifiers for fine-grained UI controls.
  final ValueNotifier<int> selectedTabNotifier;
  final ValueNotifier<int> selectedStageNumberNotifier;
  final ValueNotifier<String> searchQueryNotifier;
  final ValueNotifier<QuestCategory> selectedQuestCategoryNotifier;
  final ValueNotifier<BadgeCategory> selectedBadgeCategoryNotifier;

  // ─── Read-Only State Getters ────────────────────────────────────────────────

  PlayerProfile get playerProfile => _playerProfile;
  List<Quest> get quests => List<Quest>.unmodifiable(_quests);
  List<StageNode> get stages => List<StageNode>.unmodifiable(_stages);
  List<EquipmentItem> get equipment =>
      List<EquipmentItem>.unmodifiable(_equipment);
  List<AchievementBadge> get badges =>
      List<AchievementBadge>.unmodifiable(_badges);
  List<ChronicleEntry> get chronicleEntries =>
      List<ChronicleEntry>.unmodifiable(_chronicleEntries);
  bool get manaWellHarvested => _manaWellHarvested;
  bool hasChronicleEntryForQuest(String questId) =>
      _chronicleEntries.any((ChronicleEntry entry) => entry.questId == questId);

  bool get isInitializing => _isInitializing;
  bool get isInitialized => _isInitialized;
  String? get storageError => _storageError;
  List<String> get recoveryWarnings =>
      List<String>.unmodifiable(_recoveryWarnings);
  bool get isLoadingWeather => _isLoadingWeather;
  String? get weatherError => _weatherError;
  RealmWeather? get realmWeather => _realmWeather;
  bool get isFetchingLocation => _isFetchingLocation;
  DeviceLocationResult? get lastLocationResult => _lastLocationResult;

  /// Featured legendary quest shown at the top of Quest Discovery.
  Quest get featuredQuest => _quests.firstWhere(
    (Quest q) => q.isFeatured,
    orElse: () => _quests.first,
  );

  /// Count of quests currently accepted or active in the realm.
  int get activeQuestsCount =>
      _quests.where((Quest q) => q.isAccepted && !q.isCompleted).length;

  /// Currently selected stage on the Adventure Map (defaults to Stage 21).
  StageNode get selectedStage {
    final int stageNum = selectedStageNumberNotifier.value;
    return _stages.firstWhere(
      (StageNode s) => s.stageNumber == stageNum,
      orElse: () => _stages.firstWhere(
        (StageNode s) => s.stageNumber == 21,
        orElse: () => _stages.last,
      ),
    );
  }

  /// Looks up a [Quest] by ID, falling back to the first quest if missing.
  Quest getQuestById(String? questId) {
    if (questId == null || questId.isEmpty) {
      return _quests.first;
    }
    return _quests.firstWhere(
      (Quest q) => q.id == questId,
      orElse: () => _quests.first,
    );
  }

  /// Returns non-featured quests filtered by search query and category.
  List<Quest> get filteredDiscoveryQuests {
    final String query = searchQueryNotifier.value.trim().toLowerCase();
    final QuestCategory category = selectedQuestCategoryNotifier.value;

    return _quests.where((Quest quest) {
      if (quest.isFeatured) return false;
      if (quest.isCompleted && quest.id.startsWith('quest_stage')) return false;

      final bool matchesCategory =
          category == QuestCategory.all || quest.category == category;

      final bool matchesQuery =
          query.isEmpty ||
          quest.title.toLowerCase().contains(query) ||
          quest.description.toLowerCase().contains(query) ||
          quest.locationName.toLowerCase().contains(query) ||
          quest.disciplineTag.toLowerCase().contains(query) ||
          quest.bonusReward.toLowerCase().contains(query);

      return matchesCategory && matchesQuery;
    }).toList();
  }

  bool isQuestRewardClaimed(String questId) =>
      _claimedRewardQuestIds.contains(questId);

  List<AchievementBadge> get lastUnlockedBadges =>
      List<AchievementBadge>.unmodifiable(_lastUnlockedBadges);

  int get lastBadgeXpBonusAwarded => _lastBadgeXpBonusAwarded;

  /// Returns active (accepted and incomplete) quests matching [activeQuestsCount].
  List<Quest> get activeQuests =>
      _quests.where((Quest q) => q.isAccepted && !q.isCompleted).toList();

  /// Returns completed quests whose rewards have been claimed.
  List<Quest> get completedQuests =>
      _quests.where((Quest q) => q.isCompleted).toList();

  /// Returns quests that have been accepted by the hero (active + completed).
  List<Quest> get acceptedQuests =>
      _quests.where((Quest q) => q.isAccepted).toList();

  /// Real actionable notifications derived strictly from current realm state.
  List<RealmNotification> get notifications {
    final List<RealmNotification> items = <RealmNotification>[];
    if (_recoveryWarnings.isNotEmpty) {
      items.add(
        RealmNotification(
          id: 'notif_storage_recovery',
          title: 'Realm data recovered',
          subtitle: _recoveryWarnings.first,
          kind: RealmNotificationKind.storageWarning,
          icon: Icons.warning_amber_rounded,
          targetTabIndex: 3,
        ),
      );
    }
    for (final Quest quest in _quests) {
      if (quest.isEligibleForCompletion &&
          !_claimedRewardQuestIds.contains(quest.id)) {
        items.add(
          RealmNotification(
            id: 'notif_quest_ready_${quest.id}',
            title: 'Reward ready to claim',
            subtitle: '${quest.title} (+${quest.xpReward} XP)',
            kind: RealmNotificationKind.questReady,
            icon: Icons.workspace_premium_rounded,
            targetQuestId: quest.id,
          ),
        );
      }
    }
    if (!_manaWellHarvested) {
      items.add(
        const RealmNotification(
          id: 'notif_mana_well',
          title: 'Mana Well charged',
          subtitle: 'Harvest +50 XP, +250 Energy, and +10 Rubies on the map',
          kind: RealmNotificationKind.manaWellReady,
          icon: Icons.auto_awesome_rounded,
          targetTabIndex: 0,
        ),
      );
    }
    for (final AchievementBadge badge in _badges) {
      if (badge.isUnlocked && badge.isRecent) {
        items.add(
          RealmNotification(
            id: 'notif_badge_${badge.id}',
            title: 'Badge unlocked: ${badge.title}',
            subtitle: badge.description,
            kind: RealmNotificationKind.badgeUnlocked,
            icon: badge.icon,
            targetTabIndex: 3,
          ),
        );
      }
    }
    return List<RealmNotification>.unmodifiable(items);
  }

  /// Returns achievement badges filtered by the selected [BadgeCategory].
  List<AchievementBadge> get filteredBadges {
    final BadgeCategory category = selectedBadgeCategoryNotifier.value;
    if (category == BadgeCategory.all) {
      return List<AchievementBadge>.unmodifiable(_badges);
    }
    if (category == BadgeCategory.recent) {
      return _badges.where((AchievementBadge b) => b.isRecent).toList();
    }
    return _badges
        .where((AchievementBadge b) => b.category == category)
        .toList();
  }

  /// Returns chronicle entries linked to [questId].
  List<ChronicleEntry> entriesForQuest(String questId) {
    return _chronicleEntries
        .where((ChronicleEntry entry) => entry.questId == questId)
        .toList();
  }

  /// Computes real geodesic distance in meters from the last verified GPS fix
  /// to [quest]'s target waypoint coordinates, or `null` if unavailable.
  double? distanceToQuestMeters(Quest quest) {
    final DeviceLocationResult? gps = _lastLocationResult;
    if (gps == null || !gps.isSuccess || !quest.hasTargetCoordinates) {
      return null;
    }
    return _locationService.distanceBetweenMeters(
      startLatitude: gps.latitude!,
      startLongitude: gps.longitude!,
      endLatitude: quest.targetLatitude!,
      endLongitude: quest.targetLongitude!,
    );
  }

  /// Formats real GPS distance to [quest] when synced, falling back to [quest.distanceLabel].
  String formatDistanceToQuest(Quest quest) {
    final double? meters = distanceToQuestMeters(quest);
    if (meters == null) return quest.distanceLabel;
    if (meters < 1000) {
      return '${meters.round()} m away';
    }
    return '${(meters / 1000).toStringAsFixed(1)} km away';
  }

  /// Whether the hero's latest GPS coordinates lie within [waypointProximityMeters]
  /// of [quest]'s target coordinates.
  bool isWithinQuestWaypoint(Quest quest) {
    final double? meters = distanceToQuestMeters(quest);
    if (meters == null) return false;
    return meters <= waypointProximityMeters;
  }

  // ─── Initialization & Persistence ───────────────────────────────────────────

  /// Clears any partial-recovery diagnostic banner once acknowledged.
  void dismissRecoveryWarnings() {
    if (_recoveryWarnings.isEmpty) return;
    _recoveryWarnings = const <String>[];
    notifyListeners();
  }

  /// Restores persisted state from [LocalStorageService] and triggers initial
  /// live realm weather synchronization without blocking UI rendering.
  Future<void> initialize({bool fetchWeather = true}) {
    if (_isInitializing && _initFuture != null) {
      return _initFuture!;
    }
    if (_isInitialized) {
      return Future<void>.value();
    }
    _initFuture = _initializeInternal(fetchWeather: fetchWeather);
    return _initFuture!;
  }

  Future<void> _initializeInternal({required bool fetchWeather}) async {
    _isInitializing = true;
    _storageError = null;
    _recoveryWarnings = const <String>[];
    notifyListeners();

    bool needsSerializedSeedOrRecoveryWrite = false;

    try {
      final PersistedGameSnapshot? snapshot = await _storageService
          .loadSnapshot();
      if (snapshot != null) {
        _playerProfile = snapshot.playerProfile;
        if (snapshot.quests.isNotEmpty) {
          _quests = List<Quest>.of(snapshot.quests);
        }
        if (snapshot.stages.isNotEmpty) {
          _stages = List<StageNode>.of(snapshot.stages);
        }
        if (snapshot.equipment.isNotEmpty) {
          _equipment = List<EquipmentItem>.of(snapshot.equipment);
        }
        if (snapshot.badges.isNotEmpty) {
          _badges = List<AchievementBadge>.of(snapshot.badges);
        }
        _chronicleEntries = List<ChronicleEntry>.of(snapshot.chronicleEntries);
        _claimedRewardQuestIds = Set<String>.of(snapshot.claimedRewardQuestIds);
        _awardedBadgeIds = Set<String>.of(snapshot.awardedBadgeIds);
        for (final Quest q in _quests) {
          if (q.isCompleted) {
            _claimedRewardQuestIds.add(q.id);
          }
        }
        _syncBadgeTotals();
        _manaWellHarvested = snapshot.manaWellHarvested;
        selectedStageNumberNotifier.value = snapshot.selectedStageNumber;
        if (snapshot.hasRecoveryWarnings) {
          _recoveryWarnings = snapshot.recoveryWarnings;
          needsSerializedSeedOrRecoveryWrite = true;
        }
      } else {
        // Persist initial seed snapshot through the serialized persistence queue.
        needsSerializedSeedOrRecoveryWrite = true;
      }
      _isInitialized = true;
    } on StorageException catch (error) {
      _storageError = error.message;
      _isInitialized = true;
    } catch (_) {
      _storageError = 'Failed to initialize local realm storage.';
      _isInitialized = true;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }

    if (needsSerializedSeedOrRecoveryWrite) {
      await _schedulePersist();
    }

    if (fetchWeather) {
      unawaited(refreshRealmWeather());
    }
  }

  /// Clears saved persistence and restores default Mystic Grove seed data.
  ///
  /// Resets in-memory state immediately and serializes the seed write through
  /// [_persistChain] so no earlier pending write
  /// can overwrite the reset, and any subsequent mutation queues cleanly after it.
  Future<void> resetAllProgress({bool rethrowOnFailure = false}) async {
    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    _storageError = null;
    _recoveryWarnings = const <String>[];
    _playerProfile = MockData.initialPlayerProfile;
    _quests = List<Quest>.of(MockData.initialQuests);
    _stages = List<StageNode>.of(MockData.initialStages);
    _equipment = List<EquipmentItem>.of(MockData.initialEquipment);
    _badges = List<AchievementBadge>.of(MockData.initialBadges);
    _chronicleEntries = List<ChronicleEntry>.of(
      MockData.initialChronicleEntries,
    );
    _claimedRewardQuestIds = MockData.initialQuests
        .where((Quest q) => q.isCompleted)
        .map((Quest q) => q.id)
        .toSet();
    _awardedBadgeIds = MockData.initialBadges
        .where((AchievementBadge b) => b.isUnlocked)
        .map((AchievementBadge b) => b.id)
        .toSet();
    _lastUnlockedBadges = const <AchievementBadge>[];
    _lastBadgeXpBonusAwarded = 0;
    _manaWellHarvested = false;
    selectedStageNumberNotifier.value = 21;
    _syncBadgeTotals();
    notifyListeners();

    final PersistedGameSnapshot resetSnapshot = _captureSnapshot();
    try {
      await _enqueuePersistTask(() async {
        try {
          await _storageService.saveSnapshot(resetSnapshot);
        } on StorageException catch (error) {
          _storageError = error.message;
          notifyListeners();
          if (rethrowOnFailure) rethrow;
        } catch (error) {
          _storageError = 'Could not reset saved SideQuest realm data.';
          notifyListeners();
          if (rethrowOnFailure) {
            throw StorageException(_storageError!, error);
          }
        }
      });
    } on StorageException {
      if (rethrowOnFailure) {
        _restoreSnapshot(previousSnapshot);
        notifyListeners();
      }
      rethrow;
    }
  }

  PersistedGameSnapshot _captureSnapshot() {
    return PersistedGameSnapshot(
      playerProfile: _playerProfile,
      quests: List<Quest>.of(_quests),
      stages: List<StageNode>.of(_stages),
      equipment: List<EquipmentItem>.of(_equipment),
      badges: List<AchievementBadge>.of(_badges),
      chronicleEntries: List<ChronicleEntry>.of(_chronicleEntries),
      manaWellHarvested: _manaWellHarvested,
      selectedStageNumber: selectedStageNumberNotifier.value,
      claimedRewardQuestIds: Set<String>.unmodifiable(_claimedRewardQuestIds),
      awardedBadgeIds: Set<String>.unmodifiable(_awardedBadgeIds),
      schemaVersion: PersistedGameSnapshot.currentSchemaVersion,
    );
  }

  void _schedulePersistDebounced({
    Duration delay = const Duration(milliseconds: 900),
  }) {
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = Timer(delay, () {
      unawaited(_schedulePersist());
    });
  }

  Future<void> _enqueuePersistTask(Future<void> Function() task) {
    final Future<void> next = _persistChain
        .catchError((Object _) {})
        .then((_) => task());
    _persistChain = next.catchError((Object _) {});
    return next;
  }

  Future<void> _schedulePersist({bool rethrowOnFailure = false}) {
    final PersistedGameSnapshot snapshot = _captureSnapshot();
    return _enqueuePersistTask(() async {
      try {
        await _storageService.saveSnapshot(snapshot);
        if (_storageError != null) {
          _storageError = null;
          notifyListeners();
        }
      } on StorageException catch (error) {
        _storageError = error.message;
        notifyListeners();
        if (rethrowOnFailure) rethrow;
      } catch (_) {
        _storageError = 'Could not save latest realm update.';
        notifyListeners();
        if (rethrowOnFailure) {
          throw StorageException(_storageError!);
        }
      }
    });
  }

  Future<void> _persistFormMutation(
    PersistedGameSnapshot previousSnapshot,
  ) async {
    try {
      await _schedulePersist(rethrowOnFailure: true);
    } on StorageException {
      _restoreSnapshot(previousSnapshot);
      notifyListeners();
      rethrow;
    }
  }

  void _restoreSnapshot(PersistedGameSnapshot snapshot) {
    _playerProfile = snapshot.playerProfile;
    _quests = List<Quest>.of(snapshot.quests);
    _stages = List<StageNode>.of(snapshot.stages);
    _equipment = List<EquipmentItem>.of(snapshot.equipment);
    _badges = List<AchievementBadge>.of(snapshot.badges);
    _chronicleEntries = List<ChronicleEntry>.of(snapshot.chronicleEntries);
    _manaWellHarvested = snapshot.manaWellHarvested;
    _claimedRewardQuestIds = Set<String>.of(snapshot.claimedRewardQuestIds);
    _awardedBadgeIds = Set<String>.of(snapshot.awardedBadgeIds);
    selectedStageNumberNotifier.value = snapshot.selectedStageNumber;
    _syncBadgeTotals();
  }

  // ─── Navigation & Filter Actions ────────────────────────────────────────────

  void setSelectedTab(int index) {
    if (index < 0 || index > 3) return;
    if (selectedTabNotifier.value != index) {
      selectedTabNotifier.value = index;
      notifyListeners();
    }
  }

  void selectStage(int stageNumber) {
    selectedStageNumberNotifier.value = stageNumber;
    notifyListeners();
    unawaited(_schedulePersist());
  }

  void setSearchQuery(String query) {
    if (searchQueryNotifier.value != query) {
      searchQueryNotifier.value = query;
      notifyListeners();
    }
  }

  void setQuestCategory(QuestCategory category) {
    if (selectedQuestCategoryNotifier.value != category) {
      selectedQuestCategoryNotifier.value = category;
      notifyListeners();
    }
  }

  void setBadgeCategory(BadgeCategory category) {
    if (selectedBadgeCategoryNotifier.value != category) {
      selectedBadgeCategoryNotifier.value = category;
      notifyListeners();
    }
  }

  // ─── Phase 2: Hero Profile Update ───────────────────────────────────────────

  Future<void> updatePlayerProfile({
    required String name,
    required String mapAlias,
    required String classTitle,
    required String currentChapter,
  }) async {
    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    _playerProfile = _playerProfile.copyWith(
      name: name.trim(),
      mapAlias: mapAlias.trim(),
      classTitle: classTitle.trim(),
      currentChapter: currentChapter.trim().toUpperCase(),
    );
    notifyListeners();
    await _persistFormMutation(previousSnapshot);
  }

  // ─── Phase 2: Custom Quest CRUD (Create, Update, Delete) ────────────────────

  Future<Quest> createQuest({
    required String title,
    required String locationName,
    required String description,
    required int durationMinutes,
    required int xpReward,
    required String bonusReward,
    required QuestCategory category,
    required QuestDifficulty difficulty,
    required String primaryObjectiveTitle,
  }) async {
    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    final int idStamp = DateTime.now().millisecondsSinceEpoch;
    final String questId = 'quest_custom_$idStamp';
    final QuestCategory effectiveCategory = category == QuestCategory.all
        ? QuestCategory.mysticGrove
        : category;

    final Quest created = Quest(
      id: questId,
      title: title.trim(),
      description: description.trim(),
      briefing: description.trim(),
      category: effectiveCategory,
      disciplineTag: _disciplineForCategory(effectiveCategory),
      disciplineSubtitle: 'Custom Expedition',
      difficulty: difficulty,
      difficultySubtitle: '${difficulty.label} Challenge',
      durationMinutes: durationMinutes,
      durationSubtitle: 'Field Pacing',
      distanceLabel: '0.5 leagues',
      locationName: locationName.trim(),
      locationOverline: locationName.trim().toUpperCase(),
      bannerTitle: title.trim(),
      nodeCode:
          'Custom Waypoint #${(_quests.length + 1).toString().padLeft(2, '0')}',
      scoutNoteCode: 'Scout Note #${70 + _quests.length}',
      xpReward: xpReward,
      bonusReward: bonusReward.trim(),
      tierLabel: 'Custom Bounty',
      secondaryTag: effectiveCategory.label,
      icon: effectiveCategory.icon,
      isAccepted: true,
      isCustom: true,
      isGpsSynchronized: _lastLocationResult?.isSuccess ?? false,
      targetLatitude: _lastLocationResult?.isSuccess == true
          ? _lastLocationResult!.latitude
          : null,
      targetLongitude: _lastLocationResult?.isSuccess == true
          ? _lastLocationResult!.longitude
          : null,
      objectives: <FieldObjective>[
        FieldObjective(
          id: 'obj_${idStamp}_1',
          title: primaryObjectiveTitle.trim(),
          subtitle: 'Tap to mark objective progress in the field',
          status: ObjectiveStatus.inProgress,
          progress: 0.25,
          remainingSeconds: durationMinutes * 60,
        ),
        FieldObjective(
          id: 'obj_${idStamp}_2',
          title: 'Record field notes in your Hero Chronicle',
          subtitle: 'Unlocks upon completing primary objective',
          status: ObjectiveStatus.locked,
          progress: 0.0,
        ),
      ],
      requiredArtifacts: const <RequiredArtifact>[
        RequiredArtifact(
          id: 'req_custom_compass',
          name: 'Rune Compass',
          statusLabel: 'Calibrated',
          icon: Icons.explore_rounded,
          isEquipped: true,
          useAmberAccent: true,
        ),
        RequiredArtifact(
          id: 'req_custom_parchment',
          name: 'Field Parchment',
          statusLabel: 'Ready',
          icon: Icons.menu_book_rounded,
          isEquipped: true,
        ),
      ],
    );

    // Insert right after featured quest so new quests appear near top of Discovery
    final int insertIndex = _quests.indexWhere((Quest q) => !q.isFeatured);
    if (insertIndex == -1) {
      _quests.add(created);
    } else {
      _quests.insert(insertIndex, created);
    }

    notifyListeners();
    await _persistFormMutation(previousSnapshot);
    return created;
  }

  Future<void> updateQuest({
    required String questId,
    required String title,
    required String locationName,
    required String description,
    required int durationMinutes,
    required int xpReward,
    required String bonusReward,
    required QuestCategory category,
    required QuestDifficulty difficulty,
    String? primaryObjectiveTitle,
  }) async {
    final int index = _quests.indexWhere((Quest q) => q.id == questId);
    if (index == -1) return;

    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    final Quest current = _quests[index];
    final QuestCategory effectiveCategory = category == QuestCategory.all
        ? current.category
        : category;

    List<FieldObjective> updatedObjectives = current.objectives;
    if (primaryObjectiveTitle != null &&
        primaryObjectiveTitle.trim().isNotEmpty &&
        updatedObjectives.isNotEmpty) {
      updatedObjectives = List<FieldObjective>.of(updatedObjectives);
      updatedObjectives[0] = updatedObjectives[0].copyWith(
        title: primaryObjectiveTitle.trim(),
      );
    }

    _quests[index] = current.copyWith(
      title: title.trim(),
      bannerTitle: title.trim(),
      locationName: locationName.trim(),
      locationOverline: locationName.trim().toUpperCase(),
      description: description.trim(),
      briefing: description.trim(),
      durationMinutes: durationMinutes,
      xpReward: xpReward,
      bonusReward: bonusReward.trim(),
      category: effectiveCategory,
      disciplineTag: _disciplineForCategory(effectiveCategory),
      difficulty: difficulty,
      objectives: updatedObjectives,
    );

    notifyListeners();
    await _persistFormMutation(previousSnapshot);
  }

  Future<bool> deleteQuest(String questId) async {
    final int index = _quests.indexWhere((Quest q) => q.id == questId);
    if (index == -1) return false;
    final Quest target = _quests[index];
    // Protect core stage-linked / featured seed quests from accidental deletion
    if (!target.isCustom) return false;

    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    _quests.removeAt(index);
    notifyListeners();
    await _persistFormMutation(previousSnapshot);
    return true;
  }

  String _disciplineForCategory(QuestCategory category) {
    switch (category) {
      case QuestCategory.mysticGrove:
        return 'Mindful Lore';
      case QuestCategory.ancientRuins:
        return 'Arcane Mastery';
      case QuestCategory.wilderness:
        return 'Foraging Craft';
      case QuestCategory.campfireLore:
        return 'Exploration';
      case QuestCategory.all:
        return 'Discovery';
    }
  }

  // ─── Phase 2: Chronicle Field Journal CRUD ──────────────────────────────────

  Future<ChronicleEntry> createChronicleEntry({
    required String title,
    required String notes,
    String moodTag = 'Discovery',
    String? questId,
    String? questTitle,
    bool attachLastGps = true,
  }) async {
    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    final DateTime now = DateTime.now();
    final bool hasGrantedGps =
        attachLastGps && (_lastLocationResult?.isSuccess ?? false);
    final double? lat = hasGrantedGps ? _lastLocationResult!.latitude : null;
    final double? lng = hasGrantedGps ? _lastLocationResult!.longitude : null;

    final ChronicleEntry entry = ChronicleEntry(
      id: 'chronicle_${now.microsecondsSinceEpoch}',
      title: title.trim(),
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
      questId: questId,
      questTitle: questTitle,
      moodTag: moodTag,
      latitude: lat,
      longitude: lng,
    );

    _chronicleEntries.insert(0, entry);

    // If created inside a Quest Portal whose currently active (inProgress)
    // objective is a journal/inscribe step, complete it without bypassing locked steps.
    if (questId != null && questId.isNotEmpty) {
      final Quest quest = getQuestById(questId);
      for (final FieldObjective objective in quest.objectives) {
        if (objective.status == ObjectiveStatus.inProgress &&
            objective.isJournalObjective) {
          _updateObjectiveProgressInternal(
            questId: questId,
            objectiveId: objective.id,
            progress: 1.0,
            remainingSeconds: 0,
            status: ObjectiveStatus.completed,
            fromChronicleEntry: true,
            emitUpdates: false,
          );
          break;
        }
      }
    }

    notifyListeners();
    await _persistFormMutation(previousSnapshot);
    return entry;
  }

  Future<void> updateChronicleEntry({
    required String entryId,
    required String title,
    required String notes,
    required String moodTag,
  }) async {
    final int index = _chronicleEntries.indexWhere(
      (ChronicleEntry e) => e.id == entryId,
    );
    if (index == -1) return;

    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    _chronicleEntries[index] = _chronicleEntries[index].copyWith(
      title: title.trim(),
      notes: notes.trim(),
      moodTag: moodTag,
      updatedAt: DateTime.now(),
    );
    notifyListeners();
    await _persistFormMutation(previousSnapshot);
  }

  Future<bool> deleteChronicleEntry(String entryId) async {
    final int index = _chronicleEntries.indexWhere(
      (ChronicleEntry entry) => entry.id == entryId,
    );
    if (index == -1) return false;

    final PersistedGameSnapshot previousSnapshot = _captureSnapshot();
    _chronicleEntries.removeAt(index);
    notifyListeners();
    await _persistFormMutation(previousSnapshot);
    return true;
  }

  // ─── Phase 2: Live Open-Meteo Weather API Integration ───────────────────────

  Future<void> refreshRealmWeather({
    bool useDeviceLocation = false,
    bool forceRefresh = false,
  }) async {
    if (_isLoadingWeather) return;
    _isLoadingWeather = true;
    _weatherError = null;
    notifyListeners();

    bool usingDefault = _lastLocationResult?.isSuccess != true;
    double latitude = usingDefault
        ? ApiConfig.defaultLatitude
        : _lastLocationResult!.latitude!;
    double longitude = usingDefault
        ? ApiConfig.defaultLongitude
        : _lastLocationResult!.longitude!;
    String regionLabel = usingDefault
        ? ApiConfig.defaultRegionLabel
        : 'Live GPS Sector';

    if (useDeviceLocation) {
      final DeviceLocationResult gps = await captureGpsReading();
      if (gps.isSuccess && gps.hasValidCoordinates) {
        latitude = gps.latitude!;
        longitude = gps.longitude!;
        regionLabel = 'Live GPS Sector';
        usingDefault = false;
      } else {
        usingDefault = true;
        latitude = ApiConfig.defaultLatitude;
        longitude = ApiConfig.defaultLongitude;
        regionLabel = ApiConfig.defaultRegionLabel;
      }
    }

    try {
      _realmWeather = await _weatherService.fetchCurrentWeather(
        latitude: latitude,
        longitude: longitude,
        regionLabel: regionLabel,
        isUsingDefaultLocation: usingDefault,
        forceRefresh: forceRefresh,
      );
      _weatherError = null;
    } on WeatherApiException catch (error) {
      _weatherError = error.message;
    } catch (_) {
      _weatherError = 'Unexpected atmospheric oracle error.';
    } finally {
      _isLoadingWeather = false;
      notifyListeners();
    }
  }

  // ─── Phase 2: Real Device GPS & Permission Integration ──────────────────────

  Future<DeviceLocationResult> captureGpsReading({
    String? verifyQuestId,
    bool refreshWeatherWithGps = false,
  }) async {
    final Future<DeviceLocationResult> request =
        _activeLocationFuture ?? _performLocationFetch();
    final DeviceLocationResult result = await request;

    if (result.isSuccess && verifyQuestId != null) {
      final int qIndex = _quests.indexWhere((Quest q) => q.id == verifyQuestId);
      if (qIndex != -1) {
        final Quest quest = _quests[qIndex];
        final double? distanceMeters = distanceToQuestMeters(quest);
        // Never treat missing/null target coordinates as a verified waypoint hit.
        final bool withinWaypoint =
            distanceMeters != null && distanceMeters <= waypointProximityMeters;
        final String distanceText = distanceMeters == null
            ? ' • No waypoint coordinates configured'
            : (distanceMeters < 1000
                  ? ' • ${distanceMeters.round()} m from waypoint'
                  : ' • ${(distanceMeters / 1000).toStringAsFixed(1)} km away');

        final List<FieldObjective> updatedObjectives = List<FieldObjective>.of(
          quest.objectives,
        );

        for (int i = 0; i < updatedObjectives.length; i++) {
          final FieldObjective obj = updatedObjectives[i];
          if (!obj.requiresGpsVerification) {
            continue;
          }

          if (obj.status == ObjectiveStatus.inProgress && withinWaypoint) {
            final bool timerStillRunning = obj.remainingSeconds > 0;
            updatedObjectives[i] = obj.copyWith(
              isGpsVerified: true,
              isGpsObjective: true,
              status: timerStillRunning
                  ? ObjectiveStatus.inProgress
                  : ObjectiveStatus.completed,
              progress: timerStillRunning ? obj.progress : 1.0,
              remainingSeconds: timerStillRunning ? obj.remainingSeconds : 0,
              subtitle:
                  'GPS Verified (${result.formattedCoordinates}$distanceText)',
            );
            // Unlock the next sequential objective if it was locked.
            if (!timerStillRunning &&
                i + 1 < updatedObjectives.length &&
                updatedObjectives[i + 1].status == ObjectiveStatus.locked) {
              updatedObjectives[i + 1] = updatedObjectives[i + 1].copyWith(
                status: ObjectiveStatus.inProgress,
                progress: 0.25,
              );
            }
          } else if (obj.status == ObjectiveStatus.inProgress &&
              !withinWaypoint) {
            updatedObjectives[i] = obj.copyWith(
              isGpsVerified: false,
              isGpsObjective: true,
              subtitle: distanceMeters == null
                  ? 'Cannot verify GPS: quest lacks waypoint coordinates'
                  : 'GPS Logged (${result.formattedCoordinates}$distanceText)',
            );
          } else if (obj.status == ObjectiveStatus.completed &&
              withinWaypoint) {
            updatedObjectives[i] = obj.copyWith(
              isGpsVerified: true,
              isGpsObjective: true,
              subtitle:
                  'GPS Verified (${result.formattedCoordinates}$distanceText)',
            );
          }
        }

        _quests[qIndex] = quest.copyWith(
          isGpsSynchronized: quest.isGpsSynchronized || withinWaypoint,
          objectives: updatedObjectives,
        );
        unawaited(_schedulePersist());
        notifyListeners();
      }
    }

    if (result.isSuccess && refreshWeatherWithGps) {
      unawaited(refreshRealmWeather());
    }

    return result;
  }

  Future<DeviceLocationResult> _performLocationFetch() {
    _isFetchingLocation = true;
    notifyListeners();

    final Future<DeviceLocationResult> future = _locationService
        .getCurrentLocation()
        .then((DeviceLocationResult raw) {
          final DeviceLocationResult normalized =
              (raw.status == DeviceLocationStatus.granted &&
                  !raw.hasValidCoordinates)
              ? const DeviceLocationResult(
                  status: DeviceLocationStatus.error,
                  message:
                      'Received invalid GPS coordinates from device sensor.',
                )
              : raw;
          _lastLocationResult = normalized;
          return normalized;
        })
        .catchError((Object _) {
          const DeviceLocationResult fallback = DeviceLocationResult(
            status: DeviceLocationStatus.error,
            message: 'Unable to read device GPS coordinates on this platform.',
          );
          _lastLocationResult = fallback;
          return fallback;
        })
        .whenComplete(() {
          _isFetchingLocation = false;
          _activeLocationFuture = null;
          notifyListeners();
        });

    _activeLocationFuture = future;
    return future;
  }

  Future<bool> openLocationSettings() {
    return _locationService.openPermissionSettings();
  }

  // ─── Gameplay & State Mutations (Preserved from Phase 1 + Persisted) ────────

  /// Marks a quest as accepted so it appears in active quests.
  void acceptQuest(String questId) {
    final int index = _quests.indexWhere((Quest q) => q.id == questId);
    if (index == -1) return;

    final Quest current = _quests[index];
    if (!current.isAccepted) {
      _quests[index] = current.copyWith(isAccepted: true);
      notifyListeners();
      unawaited(_schedulePersist());
    }
  }

  /// Toggles the saved/bookmarked status of a quest on the Quest Portal screen.
  void toggleQuestSaved(String questId) {
    final int index = _quests.indexWhere((Quest q) => q.id == questId);
    if (index == -1) return;

    final Quest current = _quests[index];
    _quests[index] = current.copyWith(isSaved: !current.isSaved);
    notifyListeners();
    unawaited(_schedulePersist());
  }

  /// Toggles equipment state of a required artifact on the Quest Portal screen.
  void toggleRequiredArtifact(String questId, String artifactId) {
    final int qIndex = _quests.indexWhere((Quest q) => q.id == questId);
    if (qIndex == -1) return;

    final Quest quest = _quests[qIndex];
    final List<RequiredArtifact> updatedArtifacts = quest.requiredArtifacts.map(
      (RequiredArtifact artifact) {
        if (artifact.id != artifactId) return artifact;
        final bool nextEquipped = !artifact.isEquipped;
        return artifact.copyWith(
          isEquipped: nextEquipped,
          statusLabel: nextEquipped ? 'Equipped' : 'Stowed',
        );
      },
    ).toList();

    _quests[qIndex] = quest.copyWith(requiredArtifacts: updatedArtifacts);
    notifyListeners();
    unawaited(_schedulePersist());
  }

  /// Toggles equipped state of an item on the Hero's Journey screen.
  void toggleEquipmentItem(String equipmentId) {
    final int index = _equipment.indexWhere(
      (EquipmentItem e) => e.id == equipmentId,
    );
    if (index == -1) return;

    final EquipmentItem current = _equipment[index];
    _equipment[index] = current.copyWith(
      isEquipped: !current.isEquipped,
      hasIndicatorDot: false,
    );
    notifyListeners();
    unawaited(_schedulePersist());
  }

  /// Updates a specific [FieldObjective] inside a quest and automatically
  /// unlocks the next locked objective when an in-progress objective completes.
  ///
  /// Enforces progression rules:
  /// - Locked or already-completed objectives cannot be modified.
  /// - Journal objectives require an inscribed Chronicle entry.
  /// - Unverified GPS objectives require GPS waypoint verification.
  /// - Timed objectives can only be advanced by [advanceObjectiveTimer].
  bool updateObjectiveProgress({
    required String questId,
    required String objectiveId,
    double? progress,
    int? remainingSeconds,
    ObjectiveStatus? status,
  }) {
    return _updateObjectiveProgressInternal(
      questId: questId,
      objectiveId: objectiveId,
      progress: progress,
      remainingSeconds: remainingSeconds,
      status: status,
    );
  }

  bool startObjectiveTimer({
    required String questId,
    required String objectiveId,
  }) {
    final int questIndex = _quests.indexWhere(
      (Quest quest) => quest.id == questId,
    );
    if (questIndex == -1) return false;
    final Quest quest = _quests[questIndex];
    final int objectiveIndex = quest.objectives.indexWhere(
      (FieldObjective objective) => objective.id == objectiveId,
    );
    if (objectiveIndex == -1) return false;
    final FieldObjective objective = quest.objectives[objectiveIndex];
    if (objective.status != ObjectiveStatus.inProgress ||
        objective.remainingSeconds <= 0 ||
        (objective.requiresGpsVerification && !objective.isGpsVerified) ||
        (objective.isJournalObjective && !hasChronicleEntryForQuest(questId))) {
      return false;
    }

    _objectiveTimerSessions.putIfAbsent(
      _objectiveTimerKey(questId, objectiveId),
      () => _ObjectiveTimerSession(
        startedAt: _now(),
        initialRemainingSeconds: objective.remainingSeconds,
        initialProgress: objective.clampedProgress,
      ),
    );
    return true;
  }

  bool advanceObjectiveTimer({
    required String questId,
    required String objectiveId,
  }) {
    final String timerKey = _objectiveTimerKey(questId, objectiveId);
    final _ObjectiveTimerSession? session = _objectiveTimerSessions[timerKey];
    if (session == null) return false;

    final int questIndex = _quests.indexWhere(
      (Quest quest) => quest.id == questId,
    );
    if (questIndex == -1) {
      _objectiveTimerSessions.remove(timerKey);
      return false;
    }
    final Quest quest = _quests[questIndex];
    final int objectiveIndex = quest.objectives.indexWhere(
      (FieldObjective objective) => objective.id == objectiveId,
    );
    if (objectiveIndex == -1) {
      _objectiveTimerSessions.remove(timerKey);
      return false;
    }
    final FieldObjective objective = quest.objectives[objectiveIndex];
    if (objective.status != ObjectiveStatus.inProgress ||
        objective.remainingSeconds <= 0) {
      _objectiveTimerSessions.remove(timerKey);
      return false;
    }

    final int elapsedSeconds = _now()
        .difference(session.startedAt)
        .inSeconds
        .clamp(0, session.initialRemainingSeconds)
        .toInt();
    if (elapsedSeconds == 0) return false;

    final int remainingSeconds =
        session.initialRemainingSeconds - elapsedSeconds;
    final double elapsedFraction =
        elapsedSeconds / session.initialRemainingSeconds;
    final double progress =
        (session.initialProgress +
                (1.0 - session.initialProgress) * elapsedFraction)
            .clamp(0.0, 1.0)
            .toDouble();
    final bool prerequisitesSatisfied =
        (!objective.requiresGpsVerification || objective.isGpsVerified) &&
        (!objective.isJournalObjective || hasChronicleEntryForQuest(questId));
    final ObjectiveStatus nextStatus =
        remainingSeconds == 0 && prerequisitesSatisfied
        ? ObjectiveStatus.completed
        : ObjectiveStatus.inProgress;

    final bool updated = _updateObjectiveProgressInternal(
      questId: questId,
      objectiveId: objectiveId,
      progress: progress,
      remainingSeconds: remainingSeconds,
      status: nextStatus,
      fromTimedTimer: true,
      fromChronicleEntry:
          objective.isJournalObjective && hasChronicleEntryForQuest(questId),
    );
    if (remainingSeconds == 0) {
      _objectiveTimerSessions.remove(timerKey);
    }
    return updated;
  }

  bool pauseObjectiveTimer({
    required String questId,
    required String objectiveId,
  }) {
    final String timerKey = _objectiveTimerKey(questId, objectiveId);
    final bool updated = advanceObjectiveTimer(
      questId: questId,
      objectiveId: objectiveId,
    );
    _objectiveTimerSessions.remove(timerKey);
    return updated;
  }

  String _objectiveTimerKey(String questId, String objectiveId) =>
      '$questId::$objectiveId';

  bool _updateObjectiveProgressInternal({
    required String questId,
    required String objectiveId,
    double? progress,
    int? remainingSeconds,
    ObjectiveStatus? status,
    bool fromChronicleEntry = false,
    bool fromGpsVerification = false,
    bool fromTimedTimer = false,
    bool emitUpdates = true,
  }) {
    final int qIndex = _quests.indexWhere((Quest q) => q.id == questId);
    if (qIndex == -1) return false;

    final Quest quest = _quests[qIndex];
    final List<FieldObjective> updatedObjectives = List<FieldObjective>.of(
      quest.objectives,
    );

    final int objIndex = updatedObjectives.indexWhere(
      (FieldObjective o) => o.id == objectiveId,
    );
    if (objIndex == -1) return false;

    final FieldObjective target = updatedObjectives[objIndex];
    if (target.status == ObjectiveStatus.locked ||
        target.status == ObjectiveStatus.completed) {
      return false;
    }
    if (target.remainingSeconds > 0 && !fromTimedTimer) {
      return false;
    }
    if (fromTimedTimer && remainingSeconds == null) {
      return false;
    }

    final double nextProgress = (progress ?? target.progress).clamp(0.0, 1.0);
    final ObjectiveStatus nextStatus =
        status ??
        (nextProgress >= 1.0 ? ObjectiveStatus.completed : target.status);

    // Prevent bypassing locked/journal/GPS workflows.
    if (nextStatus == ObjectiveStatus.locked) {
      return false;
    }
    if (nextStatus == ObjectiveStatus.completed) {
      if (target.isJournalObjective && !fromChronicleEntry) {
        return false;
      }
      if (target.requiresGpsVerification &&
          !target.isGpsVerified &&
          !fromGpsVerification) {
        return false;
      }
    }

    updatedObjectives[objIndex] = target.copyWith(
      progress: nextStatus == ObjectiveStatus.completed ? 1.0 : nextProgress,
      remainingSeconds: nextStatus == ObjectiveStatus.completed
          ? 0
          : (remainingSeconds ?? target.remainingSeconds),
      status: nextStatus,
      isGpsVerified:
          target.isGpsVerified ||
          (fromGpsVerification && nextStatus == ObjectiveStatus.completed),
    );

    // If this objective just completed, unlock the next locked objective in sequence.
    if (nextStatus == ObjectiveStatus.completed &&
        objIndex + 1 < updatedObjectives.length &&
        updatedObjectives[objIndex + 1].status == ObjectiveStatus.locked) {
      updatedObjectives[objIndex + 1] = updatedObjectives[objIndex + 1]
          .copyWith(status: ObjectiveStatus.inProgress, progress: 0.25);
    }

    _quests[qIndex] = quest.copyWith(
      isAccepted: true,
      objectives: updatedObjectives,
    );
    if (emitUpdates) {
      notifyListeners();
      if (nextStatus == ObjectiveStatus.completed) {
        _persistDebounceTimer?.cancel();
        unawaited(_schedulePersist());
      } else {
        _schedulePersistDebounced();
      }
    }
    return true;
  }

  /// Advances the next eligible incomplete (non-journal, non-GPS) objective in [questId].
  bool advanceNextObjective(String questId) {
    final Quest quest = getQuestById(questId);
    for (final FieldObjective objective in quest.objectives) {
      if (objective.status == ObjectiveStatus.inProgress &&
          !objective.isJournalObjective &&
          (!objective.requiresGpsVerification || objective.isGpsVerified)) {
        return updateObjectiveProgress(
          questId: questId,
          objectiveId: objective.id,
          progress: 1.0,
          remainingSeconds: 0,
          status: ObjectiveStatus.completed,
        );
      }
    }
    return false;
  }

  /// Completes [questId], awards XP ONLY if eligible AND not previously recorded
  /// in [_claimedRewardQuestIds], updates level/calendar-day streak, unlocks
  /// Adventure Map stages, progresses matching achievement badges, and awards
  /// badge XP bonuses atomically.
  ///
  /// Returns total awarded XP (`0` if already claimed or ineligible).
  int completeQuest(String questId) {
    final int qIndex = _quests.indexWhere((Quest q) => q.id == questId);
    if (qIndex == -1) return 0;

    final Quest quest = _quests[qIndex];
    if (_claimedRewardQuestIds.contains(questId) ||
        !quest.isEligibleForCompletion) {
      return 0;
    }

    final int questXp = quest.xpReward;
    _claimedRewardQuestIds.add(questId);
    _quests[qIndex] = quest.copyWith(isAccepted: true, isCompleted: true);

    _applyXpDelta(questXp, incrementCompletedQuests: true, rubyBonus: 15);

    // Update any stage linked to this quest (e.g., Stage 21 -> completed, Stage 22 -> active).
    for (final StageNode stage in List<StageNode>.of(_stages)) {
      if (stage.linkedQuestId == questId &&
          stage.status == StageStatus.active) {
        _updateStageStatusInternal(stage.stageNumber, StageStatus.completed);
      }
    }

    // Advance matching locked badges and award XP bonuses once per newly unlocked badge.
    final ({List<AchievementBadge> unlocked, int xpBonus}) badgeResult =
        _advanceLockedBadges(quest.category);
    _lastUnlockedBadges = badgeResult.unlocked;
    _lastBadgeXpBonusAwarded = badgeResult.xpBonus;
    if (badgeResult.xpBonus > 0) {
      _applyXpDelta(badgeResult.xpBonus);
    }

    notifyListeners();
    _persistDebounceTimer?.cancel();
    unawaited(_schedulePersist());
    return questXp + badgeResult.xpBonus;
  }

  /// Awards [amount] XP to the shared [PlayerProfile], handling level-up overflow.
  void awardXp(
    int amount, {
    bool incrementCompletedQuests = false,
    int rubyBonus = 0,
  }) {
    if (amount <= 0) return;
    _applyXpDelta(
      amount,
      incrementCompletedQuests: incrementCompletedQuests,
      rubyBonus: rubyBonus,
    );
    notifyListeners();
    unawaited(_schedulePersist());
  }

  int _computeNextStreakDays(DateTime now) {
    final DateTime? previous = _playerProfile.lastQuestCompletedAt;
    if (previous == null) {
      return _playerProfile.streakDays <= 0 ? 1 : _playerProfile.streakDays + 1;
    }
    final DateTime todayDate = DateTime(now.year, now.month, now.day);
    final DateTime prevDate = DateTime(
      previous.year,
      previous.month,
      previous.day,
    );
    final int dayDiff = todayDate.difference(prevDate).inDays;
    if (dayDiff <= 0) {
      return _playerProfile.streakDays;
    }
    if (dayDiff == 1) {
      return _playerProfile.streakDays + 1;
    }
    return 1;
  }

  void _applyXpDelta(
    int amount, {
    bool incrementCompletedQuests = false,
    int rubyBonus = 0,
  }) {
    if (amount <= 0) return;

    int newCurrentXp = _playerProfile.currentXp + amount;
    int newLevel = _playerProfile.level;
    int newRequiredXp = _playerProfile.requiredXp;

    while (newCurrentXp >= newRequiredXp) {
      newCurrentXp -= newRequiredXp;
      newLevel += 1;
      newRequiredXp += 150;
    }

    final String canonicalTitle = PlayerProfile.classTitleForLevel(newLevel);
    final bool wasUsingCanonicalTitle =
        _playerProfile.classTitle ==
        PlayerProfile.classTitleForLevel(_playerProfile.level);
    final String effectiveClassTitle =
        (newLevel > _playerProfile.level && wasUsingCanonicalTitle)
        ? canonicalTitle
        : _playerProfile.classTitle;
    final ({int minLevel, String title})? nextMilestone = _playerProfile
        .copyWith(level: newLevel)
        .nextRankMilestone;

    final DateTime now = _now();
    _playerProfile = _playerProfile.copyWith(
      level: newLevel,
      currentXp: newCurrentXp,
      requiredXp: newRequiredXp,
      totalXp: _playerProfile.totalXp + amount,
      classTitle: effectiveClassTitle,
      nextClassTitle: nextMilestone?.title ?? effectiveClassTitle,
      completedQuestsCount: incrementCompletedQuests
          ? _playerProfile.completedQuestsCount + 1
          : _playerProfile.completedQuestsCount,
      streakDays: incrementCompletedQuests
          ? _computeNextStreakDays(now)
          : _playerProfile.streakDays,
      lastQuestCompletedAt: incrementCompletedQuests
          ? now
          : _playerProfile.lastQuestCompletedAt,
      rubies: _playerProfile.rubies + rubyBonus,
    );
  }

  /// Updates the [StageStatus] of [stageNumber] on the Adventure Map and unlocks
  /// the subsequent stage if [newStatus] is [StageStatus.completed].
  void updateStageStatus(int stageNumber, StageStatus newStatus) {
    final bool changed = _updateStageStatusInternal(stageNumber, newStatus);
    if (!changed) return;
    notifyListeners();
    unawaited(_schedulePersist());
  }

  bool _updateStageStatusInternal(int stageNumber, StageStatus newStatus) {
    final int sIndex = _stages.indexWhere(
      (StageNode s) => s.stageNumber == stageNumber,
    );
    if (sIndex == -1) return false;

    _stages[sIndex] = _stages[sIndex].copyWith(
      status: newStatus,
      statusBannerText: newStatus == StageStatus.completed
          ? 'STAGE CONQUERED'
          : _stages[sIndex].statusBannerText,
    );

    if (newStatus == StageStatus.completed && sIndex + 1 < _stages.length) {
      final StageNode nextStage = _stages[sIndex + 1];
      if (nextStage.status == StageStatus.locked) {
        _stages[sIndex + 1] = nextStage.copyWith(
          status: StageStatus.active,
          statusBannerText: 'NEW PORTAL UNLOCKED',
        );
        selectedStageNumberNotifier.value = nextStage.stageNumber;
      }
    }
    return true;
  }

  /// Harvests the interactive Mana Well bonus crystal on the Adventure Map.
  bool harvestManaWell() {
    if (_manaWellHarvested) return false;
    _manaWellHarvested = true;
    _playerProfile = _playerProfile.copyWith(
      energy: _playerProfile.energy + 250,
      rubies: _playerProfile.rubies + 10,
    );
    awardXp(50);
    return true;
  }

  void _syncBadgeTotals() {
    final int unlocked = _badges
        .where((AchievementBadge b) => b.isUnlocked)
        .length;
    _playerProfile = _playerProfile.copyWith(
      unlockedBadgesCount: unlocked,
      totalBadgesCount: _badges.length,
    );
  }

  ({List<AchievementBadge> unlocked, int xpBonus}) _advanceLockedBadges(
    QuestCategory completedCategory,
  ) {
    final List<AchievementBadge> newlyUnlocked = <AchievementBadge>[];
    int totalBonusXp = 0;

    for (int i = 0; i < _badges.length; i++) {
      final AchievementBadge badge = _badges[i];
      if (badge.isUnlocked) continue;

      final bool matchesCategory =
          badge.category == BadgeCategory.mastery ||
          badge.category == BadgeCategory.recent ||
          (badge.category == BadgeCategory.mystic &&
              (completedCategory == QuestCategory.mysticGrove ||
                  completedCategory == QuestCategory.ancientRuins));
      if (!matchesCategory) continue;

      final int nextProg = (badge.currentProgress + 1).clamp(
        0,
        badge.targetProgress,
      );
      final bool nowUnlocked = nextProg >= badge.targetProgress;
      final AchievementBadge updated = badge.copyWith(
        currentProgress: nextProg,
        isUnlocked: nowUnlocked,
        isRecent: nowUnlocked ? true : badge.isRecent,
      );
      _badges[i] = updated;

      if (nowUnlocked && !_awardedBadgeIds.contains(badge.id)) {
        _awardedBadgeIds.add(badge.id);
        newlyUnlocked.add(updated);
        totalBonusXp += badge.xpBonus;
      }
    }

    _syncBadgeTotals();
    return (unlocked: newlyUnlocked, xpBonus: totalBonusXp);
  }

  @override
  void dispose() {
    _persistDebounceTimer?.cancel();
    _objectiveTimerSessions.clear();
    if (_ownsWeatherService) {
      _weatherService.dispose();
    }
    selectedTabNotifier.dispose();
    selectedStageNumberNotifier.dispose();
    searchQueryNotifier.dispose();
    selectedQuestCategoryNotifier.dispose();
    selectedBadgeCategoryNotifier.dispose();
    super.dispose();
  }
}
