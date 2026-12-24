import 'package:flutter/material.dart';
import '../theme/app_icons.dart';
import 'field_objective.dart';
import 'json_parsing.dart';
import 'required_artifact.dart';

/// Filterable quest realm/category chips on the Quest Discovery screen.
enum QuestCategory {
  all(
    label: 'All Quests',
    icon: Icons.auto_awesome_rounded,
  ),
  mysticGrove(
    label: 'Mystic Grove',
    icon: Icons.forest_rounded,
  ),
  ancientRuins(
    label: 'Ancient Ruins',
    icon: Icons.account_balance_rounded,
  ),
  wilderness(
    label: 'Wilderness',
    icon: Icons.landscape_rounded,
  ),
  campfireLore(
    label: 'Campfire Lore',
    icon: Icons.local_fire_department_rounded,
  );

  const QuestCategory({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Difficulty tiers across Quest Discovery cards and the Quest Portal bento grid.
enum QuestDifficulty {
  gentle(label: 'Gentle'),
  moderate(label: 'Moderate'),
  hard(label: 'Hard'),
  mythicIII(label: 'Mythic III');

  const QuestDifficulty({required this.label});

  final String label;
}

/// Immutable model representing a SideQuest bounty/expedition across Discovery,
/// Map Stage links, and the Quest Portal briefing screen.
@immutable
class Quest {
  const Quest({
    required this.id,
    required this.title,
    required this.description,
    required this.briefing,
    required this.category,
    required this.disciplineTag,
    required this.difficulty,
    required this.durationMinutes,
    required this.distanceLabel,
    required this.locationName,
    required this.xpReward,
    required this.bonusReward,
    required this.icon,
    required this.objectives,
    required this.requiredArtifacts,
    this.locationOverline = 'SANCTUARY RUINS',
    this.bannerTitle = 'The Whispering Shrine',
    this.nodeCode = 'Active Discovery Node #08',
    this.scoutNoteCode = 'Scout Note #44',
    this.optimalPeriod = 'Optimal completion period: Dusk to Midnight',
    this.durationSubtitle = 'Outdoor Pacing',
    this.difficultySubtitle = 'Intense Focus',
    this.disciplineSubtitle = 'Arcane Attunement',
    this.tierLabel = 'Epic Tier',
    this.secondaryTag = 'Mystic Arcana',
    this.bannerAssetPath,
    this.isFeatured = false,
    this.isAccepted = false,
    this.isCompleted = false,
    this.isSaved = false,
    this.isGpsSynchronized = true,
    this.isCustom = false,
    this.targetLatitude,
    this.targetLongitude,
  });

  final String id;
  final String title;
  final String description;
  final String briefing;
  final QuestCategory category;
  final String disciplineTag;
  final QuestDifficulty difficulty;
  final int durationMinutes;
  final String distanceLabel;
  final String locationName;
  final int xpReward;
  final String bonusReward;
  final IconData icon;
  final List<FieldObjective> objectives;
  final List<RequiredArtifact> requiredArtifacts;

  // Portal header & bento metadata
  final String locationOverline;
  final String bannerTitle;
  final String nodeCode;
  final String scoutNoteCode;
  final String optimalPeriod;
  final String durationSubtitle;
  final String difficultySubtitle;
  final String disciplineSubtitle;
  final String tierLabel;
  final String secondaryTag;
  final String? bannerAssetPath;

  // State flags
  final bool isFeatured;
  final bool isAccepted;
  final bool isCompleted;
  final bool isSaved;
  final bool isGpsSynchronized;
  final bool isCustom;
  final double? targetLatitude;
  final double? targetLongitude;

  bool get hasTargetCoordinates =>
      targetLatitude != null &&
      targetLongitude != null &&
      targetLatitude!.isFinite &&
      targetLongitude!.isFinite &&
      targetLatitude! >= -90.0 &&
      targetLatitude! <= 90.0 &&
      targetLongitude! >= -180.0 &&
      targetLongitude! <= 180.0;

  int get completedObjectivesCount =>
      objectives.where((FieldObjective o) => o.isCompleted).length;

  int get equippedArtifactsCount =>
      requiredArtifacts.where((RequiredArtifact a) => a.isEquipped).length;

  /// Required artifacts that are still stowed and must be equipped before claiming.
  List<RequiredArtifact> get missingArtifacts =>
      requiredArtifacts.where((RequiredArtifact a) => !a.isEquipped).toList();

  /// Whether every required artifact listed on this quest is currently equipped.
  bool get allRequiredArtifactsEquipped =>
      requiredArtifacts.every((RequiredArtifact a) => a.isEquipped);

  bool get allObjectivesCompleted =>
      objectives.isNotEmpty &&
      completedObjectivesCount == objectives.length;

  /// A quest is eligible to award XP when all objectives are completed,
  /// all required artifacts are equipped, and its reward has not already been claimed.
  bool get isEligibleForCompletion =>
      allObjectivesCompleted && allRequiredArtifactsEquipped && !isCompleted;

  Quest copyWith({
    String? id,
    String? title,
    String? description,
    String? briefing,
    QuestCategory? category,
    String? disciplineTag,
    QuestDifficulty? difficulty,
    int? durationMinutes,
    String? distanceLabel,
    String? locationName,
    int? xpReward,
    String? bonusReward,
    IconData? icon,
    List<FieldObjective>? objectives,
    List<RequiredArtifact>? requiredArtifacts,
    String? locationOverline,
    String? bannerTitle,
    String? nodeCode,
    String? scoutNoteCode,
    String? optimalPeriod,
    String? durationSubtitle,
    String? difficultySubtitle,
    String? disciplineSubtitle,
    String? tierLabel,
    String? secondaryTag,
    String? bannerAssetPath,
    bool? isFeatured,
    bool? isAccepted,
    bool? isCompleted,
    bool? isSaved,
    bool? isGpsSynchronized,
    bool? isCustom,
    double? targetLatitude,
    double? targetLongitude,
  }) {
    return Quest(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      briefing: briefing ?? this.briefing,
      category: category ?? this.category,
      disciplineTag: disciplineTag ?? this.disciplineTag,
      difficulty: difficulty ?? this.difficulty,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      distanceLabel: distanceLabel ?? this.distanceLabel,
      locationName: locationName ?? this.locationName,
      xpReward: xpReward ?? this.xpReward,
      bonusReward: bonusReward ?? this.bonusReward,
      icon: icon ?? this.icon,
      objectives: objectives ?? this.objectives,
      requiredArtifacts: requiredArtifacts ?? this.requiredArtifacts,
      locationOverline: locationOverline ?? this.locationOverline,
      bannerTitle: bannerTitle ?? this.bannerTitle,
      nodeCode: nodeCode ?? this.nodeCode,
      scoutNoteCode: scoutNoteCode ?? this.scoutNoteCode,
      optimalPeriod: optimalPeriod ?? this.optimalPeriod,
      durationSubtitle: durationSubtitle ?? this.durationSubtitle,
      difficultySubtitle: difficultySubtitle ?? this.difficultySubtitle,
      disciplineSubtitle: disciplineSubtitle ?? this.disciplineSubtitle,
      tierLabel: tierLabel ?? this.tierLabel,
      secondaryTag: secondaryTag ?? this.secondaryTag,
      bannerAssetPath: bannerAssetPath ?? this.bannerAssetPath,
      isFeatured: isFeatured ?? this.isFeatured,
      isAccepted: isAccepted ?? this.isAccepted,
      isCompleted: isCompleted ?? this.isCompleted,
      isSaved: isSaved ?? this.isSaved,
      isGpsSynchronized: isGpsSynchronized ?? this.isGpsSynchronized,
      isCustom: isCustom ?? this.isCustom,
      targetLatitude: targetLatitude ?? this.targetLatitude,
      targetLongitude: targetLongitude ?? this.targetLongitude,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'description': description,
      'briefing': briefing,
      'category': category.name,
      'disciplineTag': disciplineTag,
      'difficulty': difficulty.name,
      'durationMinutes': durationMinutes,
      'distanceLabel': distanceLabel,
      'locationName': locationName,
      'xpReward': xpReward,
      'bonusReward': bonusReward,
      'iconKey': AppIcons.keyFor(icon),
      'objectives': objectives.map((FieldObjective o) => o.toJson()).toList(),
      'requiredArtifacts': requiredArtifacts
          .map((RequiredArtifact a) => a.toJson())
          .toList(),
      'locationOverline': locationOverline,
      'bannerTitle': bannerTitle,
      'nodeCode': nodeCode,
      'scoutNoteCode': scoutNoteCode,
      'optimalPeriod': optimalPeriod,
      'durationSubtitle': durationSubtitle,
      'difficultySubtitle': difficultySubtitle,
      'disciplineSubtitle': disciplineSubtitle,
      'tierLabel': tierLabel,
      'secondaryTag': secondaryTag,
      'bannerAssetPath': bannerAssetPath,
      'isFeatured': isFeatured,
      'isAccepted': isAccepted,
      'isCompleted': isCompleted,
      'isSaved': isSaved,
      'isGpsSynchronized': isGpsSynchronized,
      'isCustom': isCustom,
      'targetLatitude': hasTargetCoordinates ? targetLatitude : null,
      'targetLongitude': hasTargetCoordinates ? targetLongitude : null,
    };
  }

  factory Quest.fromJson(Map<String, dynamic> json) {
    final List<FieldObjective> parsedObjectives =
        JsonParsing.parseCollection<FieldObjective>(
              json['objectives'],
              FieldObjective.fromJson,
              collectionName: 'quest.objectives',
            ) ??
            const <FieldObjective>[];

    final List<RequiredArtifact> parsedArtifacts =
        JsonParsing.parseCollection<RequiredArtifact>(
              json['requiredArtifacts'],
              RequiredArtifact.fromJson,
              collectionName: 'quest.requiredArtifacts',
            ) ??
            const <RequiredArtifact>[];

    final ({double? latitude, double? longitude, bool hadInvalidCoordinate})
        coords = JsonParsing.safeCoordinatePair(
      json['targetLatitude'],
      json['targetLongitude'],
    );

    return Quest(
      id: JsonParsing.safeString(
        json['id'],
        'quest_custom',
        allowEmpty: false,
      ),
      title: JsonParsing.safeString(
        json['title'],
        'Untitled Quest',
        allowEmpty: false,
      ),
      description: JsonParsing.safeString(json['description'], ''),
      briefing: JsonParsing.safeString(json['briefing'], ''),
      category: JsonParsing.safeEnum<QuestCategory>(
        json['category'],
        QuestCategory.values,
        QuestCategory.mysticGrove,
      ),
      disciplineTag: JsonParsing.safeString(
        json['disciplineTag'],
        'Exploration',
        allowEmpty: false,
      ),
      difficulty: JsonParsing.safeEnum<QuestDifficulty>(
        json['difficulty'],
        QuestDifficulty.values,
        QuestDifficulty.moderate,
      ),
      durationMinutes: JsonParsing.safeInt(
        json['durationMinutes'],
        20,
        min: 1,
        max: 1440,
      ),
      distanceLabel: JsonParsing.safeString(
        json['distanceLabel'],
        '0.4 leagues',
        allowEmpty: false,
      ),
      locationName: JsonParsing.safeString(
        json['locationName'],
        'Mist Lands',
        allowEmpty: false,
      ),
      xpReward: JsonParsing.safeInt(
        json['xpReward'],
        150,
        min: 0,
        max: 100000,
      ),
      bonusReward: JsonParsing.safeString(
        json['bonusReward'],
        'Scout Seal',
        allowEmpty: false,
      ),
      icon: AppIcons.fromKey(
        JsonParsing.safeNullableString(json['iconKey']),
        fallback: Icons.auto_stories_rounded,
      ),
      objectives: parsedObjectives,
      requiredArtifacts: parsedArtifacts,
      locationOverline: JsonParsing.safeString(
        json['locationOverline'],
        'SANCTUARY RUINS',
        allowEmpty: false,
      ),
      bannerTitle: JsonParsing.safeString(
        json['bannerTitle'],
        'The Whispering Shrine',
        allowEmpty: false,
      ),
      nodeCode: JsonParsing.safeString(
        json['nodeCode'],
        'Custom Discovery Node',
        allowEmpty: false,
      ),
      scoutNoteCode: JsonParsing.safeString(
        json['scoutNoteCode'],
        'Scout Note #99',
        allowEmpty: false,
      ),
      optimalPeriod: JsonParsing.safeString(
        json['optimalPeriod'],
        'Optimal completion period: Dusk to Midnight',
        allowEmpty: false,
      ),
      durationSubtitle: JsonParsing.safeString(
        json['durationSubtitle'],
        'Outdoor Pacing',
        allowEmpty: false,
      ),
      difficultySubtitle: JsonParsing.safeString(
        json['difficultySubtitle'],
        'Steady Focus',
        allowEmpty: false,
      ),
      disciplineSubtitle: JsonParsing.safeString(
        json['disciplineSubtitle'],
        'Arcane Attunement',
        allowEmpty: false,
      ),
      tierLabel: JsonParsing.safeString(
        json['tierLabel'],
        'Custom Tier',
        allowEmpty: false,
      ),
      secondaryTag: JsonParsing.safeString(
        json['secondaryTag'],
        'Field Bounty',
        allowEmpty: false,
      ),
      bannerAssetPath: JsonParsing.safeNullableString(
        json['bannerAssetPath'],
        emptyAsNull: true,
      ),
      isFeatured: JsonParsing.safeBool(json['isFeatured'], false),
      isAccepted: JsonParsing.safeBool(json['isAccepted'], false),
      isCompleted: JsonParsing.safeBool(json['isCompleted'], false),
      isSaved: JsonParsing.safeBool(json['isSaved'], false),
      isGpsSynchronized: JsonParsing.safeBool(json['isGpsSynchronized'], true),
      isCustom: JsonParsing.safeBool(json['isCustom'], false),
      targetLatitude: coords.latitude,
      targetLongitude: coords.longitude,
    );
  }
}
