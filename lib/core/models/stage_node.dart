import 'package:flutter/material.dart';
import 'json_parsing.dart';

/// Progression states for waypoints along the Adventure Map S-curve trail.
enum StageStatus {
  completed,
  active,
  locked,
}

/// Immutable model representing a stage node on the Adventure Map screen
/// (Stages 15 through 22, highlighting Stage 21: Whispering Grove).
@immutable
class StageNode {
  const StageNode({
    required this.stageNumber,
    required this.title,
    required this.description,
    required this.status,
    required this.xpReward,
    required this.linkedQuestId,
    required this.normalizedX,
    required this.normalizedY,
    this.shortTag,
    this.statusBannerText = 'STAGE WAYPOINT',
    this.estimatedTimeLabel = 'Est. 3 min',
    this.livesLabel = '3 Lives',
    this.lootLabel = 'Legendary Relic',
    this.isBossStage = false,
  });

  final int stageNumber;
  final String title;
  final String description;
  final StageStatus status;
  final int xpReward;
  final String linkedQuestId;

  /// Horizontal coordinate in `[0.0, 1.0]` relative to map canvas width.
  final double normalizedX;

  /// Vertical coordinate in `[0.0, 1.0]` relative to map canvas height.
  final double normalizedY;

  final String? shortTag;
  final String statusBannerText;
  final String estimatedTimeLabel;
  final String livesLabel;
  final String lootLabel;
  final bool isBossStage;

  bool get isLocked => status == StageStatus.locked;
  bool get isActive => status == StageStatus.active;
  bool get isCompleted => status == StageStatus.completed;

  StageNode copyWith({
    int? stageNumber,
    String? title,
    String? description,
    StageStatus? status,
    int? xpReward,
    String? linkedQuestId,
    double? normalizedX,
    double? normalizedY,
    String? shortTag,
    String? statusBannerText,
    String? estimatedTimeLabel,
    String? livesLabel,
    String? lootLabel,
    bool? isBossStage,
  }) {
    return StageNode(
      stageNumber: stageNumber ?? this.stageNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      xpReward: xpReward ?? this.xpReward,
      linkedQuestId: linkedQuestId ?? this.linkedQuestId,
      normalizedX: normalizedX ?? this.normalizedX,
      normalizedY: normalizedY ?? this.normalizedY,
      shortTag: shortTag ?? this.shortTag,
      statusBannerText: statusBannerText ?? this.statusBannerText,
      estimatedTimeLabel: estimatedTimeLabel ?? this.estimatedTimeLabel,
      livesLabel: livesLabel ?? this.livesLabel,
      lootLabel: lootLabel ?? this.lootLabel,
      isBossStage: isBossStage ?? this.isBossStage,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'stageNumber': stageNumber,
      'title': title,
      'description': description,
      'status': status.name,
      'xpReward': xpReward,
      'linkedQuestId': linkedQuestId,
      'normalizedX': normalizedX,
      'normalizedY': normalizedY,
      'shortTag': shortTag,
      'statusBannerText': statusBannerText,
      'estimatedTimeLabel': estimatedTimeLabel,
      'livesLabel': livesLabel,
      'lootLabel': lootLabel,
      'isBossStage': isBossStage,
    };
  }

  factory StageNode.fromJson(Map<String, dynamic> json) {
    final Object? rawStageNum = json['stageNumber'];
    final int safeStageNum = (rawStageNum is num &&
            rawStageNum.isFinite &&
            rawStageNum.toInt() >= 1 &&
            rawStageNum.toInt() <= 999)
        ? rawStageNum.toInt()
        : JsonParsing.safeInt(rawStageNum, 15, min: 1, max: 999);

    return StageNode(
      stageNumber: safeStageNum,
      title: JsonParsing.safeString(
        json['title'],
        'Stage $safeStageNum Waypoint',
        allowEmpty: false,
      ),
      description: JsonParsing.safeString(json['description'], ''),
      status: JsonParsing.safeEnum<StageStatus>(
        json['status'],
        StageStatus.values,
        StageStatus.locked,
      ),
      xpReward: JsonParsing.safeInt(
        json['xpReward'],
        150,
        min: 0,
        max: 100000,
      ),
      linkedQuestId: JsonParsing.safeString(
        json['linkedQuestId'],
        'quest_whispering_shrine',
        allowEmpty: false,
      ),
      normalizedX: JsonParsing.safeDouble(
        json['normalizedX'],
        0.5,
        min: 0.0,
        max: 1.0,
      ),
      normalizedY: JsonParsing.safeDouble(
        json['normalizedY'],
        0.5,
        min: 0.0,
        max: 1.0,
      ),
      shortTag: JsonParsing.safeNullableString(
        json['shortTag'],
        emptyAsNull: true,
      ),
      statusBannerText: JsonParsing.safeString(
        json['statusBannerText'],
        'STAGE WAYPOINT',
        allowEmpty: false,
      ),
      estimatedTimeLabel: JsonParsing.safeString(
        json['estimatedTimeLabel'],
        'Est. 3 min',
        allowEmpty: false,
      ),
      livesLabel: JsonParsing.safeString(
        json['livesLabel'],
        '3 Lives',
        allowEmpty: false,
      ),
      lootLabel: JsonParsing.safeString(
        json['lootLabel'],
        'Legendary Relic',
        allowEmpty: false,
      ),
      isBossStage: JsonParsing.safeBool(json['isBossStage'], false),
    );
  }
}
