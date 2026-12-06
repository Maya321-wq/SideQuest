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

  double get clampedProgress =>
      progress.isFinite ? progress.clamp(0.0, 1.0).toDouble() : 0.0;

  int get percentage => (clampedProgress * 100).round();

  bool get isCompleted => status == ObjectiveStatus.completed;

  /// Whether this objective must be fulfilled by inscribing a Chronicle entry.
  bool get isJournalObjective {
    final String lower = title.toLowerCase();
    return lower.contains('journal') ||
        lower.contains('inscribe') ||
        lower.contains('chronicle');
  }

  /// Whether this objective tracks a GPS waypoint arrival/check-in.
  bool get requiresGpsVerification {
    final String lowerTitle = title.toLowerCase();
    final String lowerSubtitle = subtitle.toLowerCase();
    return isGpsVerified ||
        lowerSubtitle.contains('gps') ||
        lowerTitle.contains('gps') ||
        lowerTitle.contains('waypoint') ||
        lowerTitle.contains('reach ') ||
        lowerTitle.contains('arrive at ') ||
        lowerTitle.contains('journey to ');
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
  }) {
    return FieldObjective(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isGpsVerified: isGpsVerified ?? this.isGpsVerified,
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
    );
  }
}
