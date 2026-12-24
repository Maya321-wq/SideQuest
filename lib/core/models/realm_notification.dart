import 'package:flutter/material.dart';

/// Semantic category for live, state-derived SideQuest notifications.
enum RealmNotificationKind {
  questReady,
  badgeUnlocked,
  stageUnlocked,
  manaWellReady,
  storageWarning,
}

/// Real notification derived strictly from [GameStateRepository] state.
///
/// Replaces hardcoded static bell dots with truthful actionable alerts.
@immutable
class RealmNotification {
  const RealmNotification({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.kind,
    required this.icon,
    this.targetTabIndex,
    this.targetQuestId,
  });

  final String id;
  final String title;
  final String subtitle;
  final RealmNotificationKind kind;
  final IconData icon;
  final int? targetTabIndex;
  final String? targetQuestId;
}
