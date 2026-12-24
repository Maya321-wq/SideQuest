import 'package:flutter/material.dart';
import 'json_parsing.dart';

/// Completion state of a [FieldObjective] inside the Quest Portal.
enum ObjectiveStatus {
  completed(label: 'Done'),
  inProgress(label: 'In Progress'),
  locked(label: 'Locked');

  const ObjectiveStatus({required this.label});

  final String label;
}

/// Immutable model representing a single checklist objective on the Quest Portal screen.
@immutable
class FieldObjective {
  const FieldObjective({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.status,
    this.progress = 0.0,
    this.remainingSeconds = 0,
    this.isGpsVerified = false,
    this.isGpsObjective,
    this.isJournalObjectiveOverride,
  });

  final String id;
  final String title;
  final String subtitle;
  final ObjectiveStatus status;

  /// Progress value clamped in `[0.0, 1.0]`.
  final double progress;

  /// Remaining timer seconds for timed objectives (e.g., `320` -> `05:20`).
  final int remainingSeconds;

  /// Whether this objective was verified via proximity GPS.
  final bool isGpsVerified;

  /// Explicit persisted classification for GPS waypoint objectives.
  ///
  /// When `null` (legacy persisted records), falls back to conservative keyword
  /// inspection for migration compatibility only.
  final bool? isGpsObjective;

  /// Optional explicit override for journal/chronicle objectives.
  final bool? isJournalObjectiveOverride;

  double get clampedProgress =>
      progress.isFinite ? progress.clamp(0.0, 1.0).toDouble() : 0.0;

  int get percentage => (clampedProgress * 100).round();

  bool get isCompleted => status == ObjectiveStatus.completed;

  /// Whether this objective must be fulfilled by inscribing a Chronicle entry.
  bool get isJournalObjective {
    if (isJournalObjectiveOverride != null) {
      return isJournalObjectiveOverride!;
    }
    final String lower = title.toLowerCase();
    return lower.contains('field journal') ||
        lower.contains('inscribe') ||
        lower.contains('chronicle');
  }

  /// Whether this objective requires GPS waypoint arrival verification.
  ///
  /// Prefers the explicit [isGpsObjective] flag to avoid misclassifying custom
  /// quests (e.g. "Reach out to a mentor").
  bool get requiresGpsVerification {
    if (isGpsObjective != null) {
      return isGpsObjective!;
    }
    if (isGpsVerified) return true;
    final String lowerSubtitle = subtitle.toLowerCase();
    final String lowerTitle = title.toLowerCase();
    return lowerSubtitle.contains('proximity gps') ||
        lowerSubtitle.contains('gps verified') ||
        lowerSubtitle.contains('gps logged') ||
        lowerSubtitle.contains('requires gps') ||
        lowerTitle.contains('[gps]') ||
        lowerTitle.contains('gps waypoint');
  }

  String get formattedRemainingTime {
    final int safeSeconds = remainingSeconds < 0 ? 0 : remainingSeconds;
    final int minutes = safeSeconds ~/ 60;
    final int seconds = safeSeconds % 60;
    final String mm = minutes.toString().padLeft(2, '0');
    final String ss = seconds.toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  FieldObjective copyWith({
    String? id,
    String? title,
    String? subtitle,
    ObjectiveStatus? status,
    double? progress,
    int? remainingSeconds,
    bool? isGpsVerified,
    bool? isGpsObjective,
    bool? isJournalObjectiveOverride,
  }) {
    return FieldObjective(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isGpsVerified: isGpsVerified ?? this.isGpsVerified,
      isGpsObjective: isGpsObjective ?? this.isGpsObjective,
      isJournalObjectiveOverride:
          isJournalObjectiveOverride ?? this.isJournalObjectiveOverride,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'status': status.name,
      'progress': clampedProgress,
      'remainingSeconds': remainingSeconds < 0 ? 0 : remainingSeconds,
      'isGpsVerified': isGpsVerified,
      'isGpsObjective': isGpsObjective ?? requiresGpsVerification,
      'isJournalObjective': isJournalObjective,
    };
  }

  factory FieldObjective.fromJson(Map<String, dynamic> json) {
    final ObjectiveStatus resolvedStatus = JsonParsing.safeEnum<ObjectiveStatus>(
      json['status'],
      ObjectiveStatus.values,
      ObjectiveStatus.inProgress,
    );
    final double safeProgress = resolvedStatus == ObjectiveStatus.completed
        ? 1.0
        : JsonParsing.safeDouble(
            json['progress'],
            0.0,
            min: 0.0,
            max: 1.0,
          );
    final int safeSeconds = resolvedStatus == ObjectiveStatus.completed
        ? 0
        : JsonParsing.safeInt(
            json['remainingSeconds'],
            0,
            min: 0,
            max: 86400,
          );
    final Object? rawGpsFlag = json['isGpsObjective'];
    final Object? rawJournalFlag = json['isJournalObjective'];
    return FieldObjective(
      id: JsonParsing.safeString(
        json['id'],
        'obj_unknown',
        allowEmpty: false,
      ),
      title: JsonParsing.safeString(
        json['title'],
        'Field Objective',
        allowEmpty: false,
      ),
      subtitle: JsonParsing.safeString(json['subtitle'], ''),
      status: resolvedStatus,
      progress: safeProgress,
      remainingSeconds: safeSeconds,
      isGpsVerified: JsonParsing.safeBool(json['isGpsVerified'], false),
      isGpsObjective: rawGpsFlag is bool ? rawGpsFlag : null,
      isJournalObjectiveOverride:
          rawJournalFlag is bool ? rawJournalFlag : null,
    );
  }
}
