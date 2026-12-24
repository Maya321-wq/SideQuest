import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/mock_data.dart';
import '../models/achievement_badge.dart';
import '../models/chronicle_entry.dart';
import '../models/equipment_item.dart';
import '../models/json_parsing.dart';
import '../models/player_profile.dart';
import '../models/quest.dart';
import '../models/stage_node.dart';

/// Exception thrown when persistent local storage fails to read or write.
class StorageException implements Exception {
  const StorageException(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => 'StorageException: $message';
}

/// Complete serialized snapshot of the SideQuest realm state (Schema v3).
class PersistedGameSnapshot {
  const PersistedGameSnapshot({
    required this.playerProfile,
    required this.quests,
    required this.stages,
    required this.equipment,
    required this.badges,
    required this.chronicleEntries,
    required this.manaWellHarvested,
    required this.selectedStageNumber,
    this.claimedRewardQuestIds = const <String>{},
    this.awardedBadgeIds = const <String>{},
    this.schemaVersion = currentSchemaVersion,
    this.recoveryWarnings = const <String>[],
  });

  static const int currentSchemaVersion = 3;

  final PlayerProfile playerProfile;
  final List<Quest> quests;
  final List<StageNode> stages;
  final List<EquipmentItem> equipment;
  final List<AchievementBadge> badges;
  final List<ChronicleEntry> chronicleEntries;
  final bool manaWellHarvested;
  final int selectedStageNumber;

  /// Immutable reward ledger preventing duplicate quest XP/ruby/streak claims
  /// even across app restarts, rapid interactions, or quest edits/deletions.
  final Set<String> claimedRewardQuestIds;

  /// Immutable badge XP bonus ledger preventing duplicate badge bonus payouts.
  final Set<String> awardedBadgeIds;

  final int schemaVersion;
  final List<String> recoveryWarnings;

  bool get hasRecoveryWarnings => recoveryWarnings.isNotEmpty;

  String get recoverySummary => recoveryWarnings.isEmpty
      ? ''
      : 'Recovered partial realm data (${recoveryWarnings.length} issue${recoveryWarnings.length == 1 ? '' : 's'}): ${recoveryWarnings.first}';

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'version': schemaVersion,
      'playerProfile': playerProfile.toJson(),
      'quests': quests.map((Quest q) => q.toJson()).toList(),
      'stages': stages.map((StageNode s) => s.toJson()).toList(),
      'equipment': equipment.map((EquipmentItem e) => e.toJson()).toList(),
      'badges': badges.map((AchievementBadge b) => b.toJson()).toList(),
      'chronicleEntries':
          chronicleEntries.map((ChronicleEntry c) => c.toJson()).toList(),
      'manaWellHarvested': manaWellHarvested,
      'selectedStageNumber': selectedStageNumber,
      'claimedRewardQuestIds': claimedRewardQuestIds.toList()..sort(),
      'awardedBadgeIds': awardedBadgeIds.toList()..sort(),
    };
  }

  /// Parses and migrates a v1/v2/v3 snapshot JSON payload into Schema v3.
  factory PersistedGameSnapshot.fromJson(Map<String, dynamic> json) {
    final bool hasAnyRecognizedKey = json.containsKey('playerProfile') ||
        json.containsKey('quests') ||
        json.containsKey('stages') ||
        json.containsKey('equipment') ||
        json.containsKey('badges') ||
        json.containsKey('chronicleEntries');
    if (!hasAnyRecognizedKey) {
      throw const FormatException(
        'Snapshot JSON does not contain recognizable SideQuest state.',
      );
    }

    final List<String> warnings = <String>[];
    final int sourceVersion = JsonParsing.safeInt(
      json['version'],
      2,
      min: 1,
      max: 100,
    );

    if (sourceVersion < currentSchemaVersion) {
      warnings.add(
        'Migrated saved realm snapshot from schema v$sourceVersion to v$currentSchemaVersion.',
      );
    }

    // 1. PlayerProfile (field-level recovery or default fallback)
    final Map<String, dynamic>? profileMap =
        JsonParsing.asStringKeyMap(json['playerProfile']);
    final PlayerProfile rawProfile;
    if (profileMap != null) {
      rawProfile = PlayerProfile.fromJson(profileMap);
    } else {
      warnings.add(
        'Hero profile data had an invalid structure; restored defaults.',
      );
      rawProfile = MockData.initialPlayerProfile;
    }

    // 2. Non-empty core collections (isolate malformed items, fallback per collection)
    List<T> parseRequiredCollection<T>(
      String key,
      T Function(Map<String, dynamic>) itemParser,
      List<T> seedFallback,
    ) {
      final List<T>? parsed = JsonParsing.parseCollection<T>(
        json[key],
        itemParser,
        collectionName: key,
        warnings: warnings,
      );
      if (parsed == null) {
        warnings.add('Collection "$key" had invalid structure; restored defaults.');
        return List<T>.of(seedFallback);
      }
      if (parsed.isEmpty) {
        warnings.add('Collection "$key" had no valid entries; restored defaults.');
        return List<T>.of(seedFallback);
      }
      return parsed;
    }

    final List<Quest> resolvedQuests = parseRequiredCollection<Quest>(
      'quests',
      Quest.fromJson,
      MockData.initialQuests,
    );
    final List<StageNode> resolvedStages = parseRequiredCollection<StageNode>(
      'stages',
      StageNode.fromJson,
      MockData.initialStages,
    );
    final List<EquipmentItem> resolvedEquipment =
        parseRequiredCollection<EquipmentItem>(
      'equipment',
      EquipmentItem.fromJson,
      MockData.initialEquipment,
    );
    final List<AchievementBadge> resolvedBadges =
        parseRequiredCollection<AchievementBadge>(
      'badges',
      AchievementBadge.fromJson,
      MockData.initialBadges,
    );

    // 3. Synchronize badge totals strictly with actual badge collection (fixes mismatch bug).
    final int derivedUnlockedBadges =
        resolvedBadges.where((AchievementBadge b) => b.isUnlocked).length;
    final int derivedTotalBadges = resolvedBadges.length;
    final PlayerProfile resolvedProfile = rawProfile.copyWith(
      unlockedBadgesCount: derivedUnlockedBadges,
      totalBadgesCount: derivedTotalBadges,
    );

    // 4. Chronicle entries (empty list [] is valid if user deleted all entries)
    final List<ChronicleEntry>? parsedChronicles =
        JsonParsing.parseCollection<ChronicleEntry>(
      json['chronicleEntries'],
      ChronicleEntry.fromJson,
      collectionName: 'chronicleEntries',
      warnings: warnings,
    );
    final List<ChronicleEntry> resolvedChronicles;
    if (parsedChronicles != null) {
      resolvedChronicles = parsedChronicles;
    } else if (!json.containsKey('chronicleEntries') ||
        json['chronicleEntries'] == null) {
      resolvedChronicles = List<ChronicleEntry>.of(
        MockData.initialChronicleEntries,
      );
    } else {
      warnings.add(
        'Collection "chronicleEntries" had invalid structure; restored defaults.',
      );
      resolvedChronicles = List<ChronicleEntry>.of(
        MockData.initialChronicleEntries,
      );
    }

    // Check if any chronicle entry dropped invalid coordinates during recovery
    final Object? rawChronicleList = json['chronicleEntries'];
    if (rawChronicleList is List) {
      for (int i = 0; i < rawChronicleList.length; i++) {
        final Map<String, dynamic>? itemMap =
            JsonParsing.asStringKeyMap(rawChronicleList[i]);
        if (itemMap != null) {
          final ({
            double? latitude,
            double? longitude,
            bool hadInvalidCoordinate
          }) coords = JsonParsing.safeCoordinatePair(
            itemMap['latitude'],
            itemMap['longitude'],
          );
          if (coords.hadInvalidCoordinate) {
            warnings.add(
              'Omitted invalid coordinates on chronicle entry at index $i.',
            );
          }
        }
      }
    }

    // 5. Reward & badge ledgers (backfill from completed quests/unlocked badges on v2 -> v3 migration)
    Set<String> parseStringSet(Object? raw) {
      if (raw is! List) return <String>{};
      return raw
          .whereType<String>()
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .toSet();
    }

    final Set<String> claimedQuestIds =
        parseStringSet(json['claimedRewardQuestIds']);
    for (final Quest quest in resolvedQuests) {
      if (quest.isCompleted) {
        claimedQuestIds.add(quest.id);
      }
    }

    final Set<String> awardedBadgeIds =
        parseStringSet(json['awardedBadgeIds']);
    if (sourceVersion < currentSchemaVersion && awardedBadgeIds.isEmpty) {
      for (final AchievementBadge badge in resolvedBadges) {
        if (badge.isUnlocked) {
          awardedBadgeIds.add(badge.id);
        }
      }
    }

    // 6. Scalar flags & selected stage validation
    final Object? rawMana = json['manaWellHarvested'];
    if (rawMana != null && rawMana is! bool) {
      warnings.add('Invalid "manaWellHarvested" flag; defaulted to false.');
    }
    final bool resolvedMana = JsonParsing.safeBool(rawMana, false);

    final int candidateStage = JsonParsing.safeInt(
      json['selectedStageNumber'],
      21,
      min: 1,
      max: 999,
    );
    final bool stageExists = resolvedStages.any(
      (StageNode s) => s.stageNumber == candidateStage,
    );
    final int resolvedSelectedStage;
    if (stageExists) {
      resolvedSelectedStage = candidateStage;
    } else {
      warnings.add(
        'Selected stage $candidateStage was not found; defaulted to active stage.',
      );
      resolvedSelectedStage = resolvedStages
          .firstWhere(
            (StageNode s) => s.stageNumber == 21,
            orElse: () => resolvedStages.last,
          )
          .stageNumber;
    }

    return PersistedGameSnapshot(
      playerProfile: resolvedProfile,
      quests: resolvedQuests,
      stages: resolvedStages,
      equipment: resolvedEquipment,
      badges: resolvedBadges,
      chronicleEntries: resolvedChronicles,
      manaWellHarvested: resolvedMana,
      selectedStageNumber: resolvedSelectedStage,
      claimedRewardQuestIds: Set<String>.unmodifiable(claimedQuestIds),
      awardedBadgeIds: Set<String>.unmodifiable(awardedBadgeIds),
      schemaVersion: currentSchemaVersion,
      recoveryWarnings: List<String>.unmodifiable(warnings),
    );
  }
}

/// Abstract persistence boundary so [GameStateRepository] stays decoupled
/// from the concrete storage backend and can be tested reliably.
abstract class LocalStorageService {
  Future<PersistedGameSnapshot?> loadSnapshot();
  Future<void> saveSnapshot(PersistedGameSnapshot snapshot);
  Future<void> clearSnapshot();
}

/// Cross-platform persistence implementation backed by [SharedPreferences].
///
/// Supports Schema v3 reads, automatic migration from legacy v2 snapshots,
/// and non-destructive backup of corrupted payloads before recovery.
class SharedPreferencesLocalStorageService implements LocalStorageService {
  SharedPreferencesLocalStorageService({
    SharedPreferences? preferences,
  }) : _preferencesOverride = preferences;

  static const String legacySnapshotKeyV2 = 'sidequest_realm_snapshot_v2';
  static const String snapshotKey = 'sidequest_realm_snapshot_v3';
  static const String corruptedBackupKey = 'sidequest_realm_corrupted_backup';

  final SharedPreferences? _preferencesOverride;
  SharedPreferences? _cachedPreferences;

  Future<SharedPreferences> _getPreferences() async {
    if (_preferencesOverride != null) return _preferencesOverride;
    if (_cachedPreferences != null) return _cachedPreferences!;
    _cachedPreferences = await SharedPreferences.getInstance();
    return _cachedPreferences!;
  }

  @override
  Future<PersistedGameSnapshot?> loadSnapshot() async {
    try {
      final SharedPreferences prefs = await _getPreferences();
      String? raw = prefs.getString(snapshotKey);
      bool loadedFromLegacy = false;

      if (raw == null || raw.trim().isEmpty) {
        final String? legacyRaw = prefs.getString(legacySnapshotKeyV2);
        if (legacyRaw != null && legacyRaw.trim().isNotEmpty) {
          raw = legacyRaw;
          loadedFromLegacy = true;
        } else {
          return null;
        }
      }

      final Object? decoded;
      try {
        decoded = jsonDecode(raw);
      } on FormatException catch (error) {
        // Preserve corrupted payload for diagnostics before failing upward.
        await prefs.setString(corruptedBackupKey, raw);
        throw StorageException(
          'Saved realm data was corrupted and backed up safely.',
          error,
        );
      }

      if (decoded is! Map<String, dynamic>) {
        await prefs.setString(corruptedBackupKey, raw);
        throw const FormatException('Root snapshot JSON is not an object.');
      }

      final PersistedGameSnapshot snapshot;
      try {
        snapshot = PersistedGameSnapshot.fromJson(decoded);
      } on FormatException catch (error) {
        await prefs.setString(corruptedBackupKey, raw);
        throw StorageException(
          'Saved realm data had an unrecognized format and was backed up safely.',
          error,
        );
      }

      if (loadedFromLegacy) {
        await saveSnapshot(snapshot);
      }
      return snapshot;
    } catch (error) {
      if (error is StorageException) rethrow;
      throw StorageException(
        'Could not load saved SideQuest realm data.',
        error,
      );
    }
  }

  @override
  Future<void> saveSnapshot(PersistedGameSnapshot snapshot) async {
    try {
      final SharedPreferences prefs = await _getPreferences();
      final String encoded = jsonEncode(snapshot.toJson());
      final bool saved = await prefs.setString(snapshotKey, encoded);
      if (!saved) {
        throw const StorageException('Device storage rejected snapshot write.');
      }
    } catch (error) {
      if (error is StorageException) rethrow;
      throw StorageException(
        'Could not persist SideQuest realm changes.',
        error,
      );
    }
  }

  @override
  Future<void> clearSnapshot() async {
    try {
      final SharedPreferences prefs = await _getPreferences();
      await prefs.remove(snapshotKey);
      await prefs.remove(legacySnapshotKeyV2);
    } catch (error) {
      throw StorageException(
        'Could not reset saved SideQuest realm data.',
        error,
      );
    }
  }
}
