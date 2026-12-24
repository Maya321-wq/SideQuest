import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/data/game_state_repository.dart';
import '../../core/models/chronicle_entry.dart';
import '../../core/models/device_location_result.dart';
import '../../core/models/field_objective.dart';
import '../../core/models/quest.dart';
import '../../core/models/required_artifact.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_decorations.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/glass_container.dart';
import '../shared/chronicle_form_sheet.dart';
import '../shared/metric_card.dart';
import 'widgets/artifact_tile.dart';
import 'widgets/objective_item.dart';

/// Separate pushed route (`/quest-portal`) for the Quest Portal Briefing screen
/// (`Image_10_b9c74fc2.png` / `Image_11_1669985a.html` and celebration dialog
/// in `Image_1_7abfc0d3.png`).
///
/// Features:
/// - Contextual TopAppBar with working Back button, Bookmark toggle, and Share action.
/// - Hero Shrine Illustration Banner (`224px`) with "Epic Tier", "Mystic Arcana",
///   "SANCTUARY RUINS", "The Whispering Shrine", and compass button.
/// - "Active Discovery Node #08" + "GPS Synchronized" pill + main title.
/// - 2×2 Bento Metrics Grid using [MetricCard].
/// - Mission Briefing card with "Scout Note #44" and optimal period note.
/// - Interactive Field Objectives checklist with elapsed-time timer progression.
/// - Required Artifacts horizontal rail (`Equipped 2/2`).
/// - Sticky bottom bar with "Save" button and "ENTER PORTAL" CTA that simulates
///   field completion, awards XP only when eligible, and presents the
///   "Quest Complete" celebration modal.
class QuestPortalScreen extends StatefulWidget {
  const QuestPortalScreen({
    super.key,
    required this.repository,
    required this.questId,
  });

  final GameStateRepository repository;
  final String questId;

  @override
  State<QuestPortalScreen> createState() => _QuestPortalScreenState();
}

class _QuestPortalScreenState extends State<QuestPortalScreen> {
  Timer? _simulationTimer;
  String? _activeTimerObjectiveId;
  bool _isSimulatingTimer = false;

  @override
  void dispose() {
    _simulationTimer?.cancel();
    final String? objectiveId = _activeTimerObjectiveId;
    if (objectiveId != null) {
      widget.repository.pauseObjectiveTimer(
        questId: widget.questId,
        objectiveId: objectiveId,
      );
    }
    super.dispose();
  }

  void _toggleTimerSimulation(Quest quest) {
    if (_isSimulatingTimer) {
      _stopTimerSimulation();
      return;
    }

    // Find an active timed objective without bypassing journal/GPS requirements.
    final FieldObjective? activeObjective = quest.objectives
        .cast<FieldObjective?>()
        .firstWhere(
          (FieldObjective? o) =>
              o != null &&
              o.status == ObjectiveStatus.inProgress &&
              o.remainingSeconds > 0 &&
              (!o.isJournalObjective ||
                  widget.repository.hasChronicleEntryForQuest(quest.id)) &&
              (!o.requiresGpsVerification || o.isGpsVerified),
          orElse: () => null,
        );

    if (activeObjective == null) {
      final FieldObjective? currentStep = quest.objectives
          .cast<FieldObjective?>()
          .firstWhere(
            (FieldObjective? o) =>
                o != null && o.status == ObjectiveStatus.inProgress,
            orElse: () => null,
          );
      if (currentStep != null && mounted) {
        final String message =
            currentStep.isJournalObjective &&
                !widget.repository.hasChronicleEntryForQuest(quest.id)
            ? 'Inscribe a Field Journal entry to complete "${currentStep.title}".'
            : currentStep.requiresGpsVerification && !currentStep.isGpsVerified
            ? 'Sync device GPS at the waypoint to complete "${currentStep.title}".'
            : 'There is no timed objective available to start.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }

    if (!widget.repository.startObjectiveTimer(
      questId: quest.id,
      objectiveId: activeObjective.id,
    )) {
      return;
    }
    _activeTimerObjectiveId = activeObjective.id;
    setState(() => _isSimulatingTimer = true);
    _simulationTimer = Timer.periodic(const Duration(seconds: 1), (
      Timer timer,
    ) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      widget.repository.advanceObjectiveTimer(
        questId: widget.questId,
        objectiveId: activeObjective.id,
      );
      final Quest latestQuest = widget.repository.getQuestById(widget.questId);
      final FieldObjective currentObj = latestQuest.objectives.firstWhere(
        (FieldObjective objective) => objective.id == activeObjective.id,
      );

      if (currentObj.isCompleted || currentObj.remainingSeconds == 0) {
        timer.cancel();
        _activeTimerObjectiveId = null;
        setState(() => _isSimulatingTimer = false);
      }
    });
  }

  void _stopTimerSimulation() {
    _simulationTimer?.cancel();
    final String? objectiveId = _activeTimerObjectiveId;
    _activeTimerObjectiveId = null;
    if (objectiveId != null) {
      widget.repository.pauseObjectiveTimer(
        questId: widget.questId,
        objectiveId: objectiveId,
      );
    }
    if (_isSimulatingTimer && mounted) {
      setState(() => _isSimulatingTimer = false);
    } else {
      _isSimulatingTimer = false;
    }
  }

  Future<void> _handleGpsCheckIn(BuildContext context, Quest quest) async {
    final DeviceLocationResult result = await widget.repository
        .captureGpsReading(
          verifyQuestId: quest.id,
          refreshWeatherWithGps: true,
        );
    if (!context.mounted) return;
    if (result.isSuccess) {
      final Quest updatedQuest = widget.repository.getQuestById(quest.id);
      final double? distMeters = widget.repository.distanceToQuestMeters(
        updatedQuest,
      );
      final String distanceNote = distMeters == null
          ? ''
          : (distMeters <= GameStateRepository.waypointProximityMeters
                ? ' • Within waypoint (${distMeters.round()} m)'
                : ' • ${widget.repository.formatDistanceToQuest(updatedQuest)}');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'GPS synced at ${result.formattedCoordinates}$distanceNote for ${quest.locationName}.',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.message),
          action: result.needsSettingsAction
              ? SnackBarAction(
                  label: 'Settings',
                  textColor: AppColors.mintAccent,
                  onPressed: () => widget.repository.openLocationSettings(),
                )
              : null,
        ),
      );
    }
  }

  Future<void> _handleInscribeChronicle(
    BuildContext context,
    Quest quest,
  ) async {
    final ChronicleEntry? entry = await ChronicleFormSheet.show(
      context,
      repository: widget.repository,
      linkedQuestId: quest.id,
      linkedQuestTitle: quest.title,
    );
    if (entry != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Inscribed "${entry.title}" into your Field Journal.'),
        ),
      );
    }
  }

  Future<void> _handleEnterPortal(BuildContext context, Quest quest) async {
    _stopTimerSimulation();

    if (quest.isCompleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.elevatedSurface,
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Reward already claimed for this expedition.',
            style: AppTypography.label,
          ),
        ),
      );
      return;
    }

    // Do not bypass incomplete, locked, journal, or GPS objectives.
    if (!quest.allObjectivesCompleted) {
      widget.repository.acceptQuest(quest.id);
      final FieldObjective? nextObjective = quest.objectives
          .cast<FieldObjective?>()
          .firstWhere(
            (FieldObjective? o) =>
                o != null && o.status == ObjectiveStatus.inProgress,
            orElse: () => null,
          );

      if (context.mounted) {
        if (nextObjective != null && nextObjective.isJournalObjective) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.elevatedSurface,
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Next objective: ${nextObjective.title}',
                style: AppTypography.label,
              ),
              action: SnackBarAction(
                label: 'Inscribe',
                textColor: AppColors.mintAccent,
                onPressed: () => _handleInscribeChronicle(context, quest),
              ),
            ),
          );
        } else if (nextObjective != null &&
            nextObjective.requiresGpsVerification &&
            !nextObjective.isGpsVerified) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.elevatedSurface,
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Verify GPS waypoint for: ${nextObjective.title}',
                style: AppTypography.label,
              ),
              action: SnackBarAction(
                label: 'Sync GPS',
                textColor: AppColors.mintAccent,
                onPressed: () => _handleGpsCheckIn(context, quest),
              ),
            ),
          );
        } else {
          final String nextTitle =
              nextObjective?.title ?? 'Remaining objectives';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppColors.elevatedSurface,
              behavior: SnackBarBehavior.floating,
              content: Text(
                'Complete ${quest.completedObjectivesCount}/${quest.objectives.length} objectives first • Next: $nextTitle',
                style: AppTypography.label,
              ),
            ),
          );
        }
      }
      return;
    }

    // Enforce required artifact loadout before claiming quest rewards.
    if (!quest.allRequiredArtifactsEquipped) {
      if (context.mounted) {
        final String missing = quest.missingArtifacts
            .map((a) => a.name)
            .join(', ');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.elevatedSurface,
            behavior: SnackBarBehavior.floating,
            content: Text(
              'Equip required artifact${quest.missingArtifacts.length == 1 ? '' : 's'} first: $missing',
              style: AppTypography.label,
            ),
          ),
        );
      }
      return;
    }

    final int awardedXp = widget.repository.completeQuest(quest.id);
    if (awardedXp > 0 && context.mounted) {
      final int badgeBonus = widget.repository.lastBadgeXpBonusAwarded;
      final String rewardSummary = badgeBonus > 0
          ? '${quest.bonusReward} · +$badgeBonus Badge Bonus XP'
          : quest.bonusReward;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext dialogContext) {
          return _QuestCompleteCelebrationDialog(
            questTitle: quest.title,
            xpAwarded: awardedXp,
            bonusReward: rewardSummary,
            onAwesome: () {
              Navigator.of(dialogContext).pop();
            },
          );
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.repository,
      builder: (BuildContext context, Widget? _) {
        final Quest quest = widget.repository.getQuestById(widget.questId);

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            children: <Widget>[
              // Ambient top/middle atmospheric glows
              Positioned(
                top: -40,
                left: 60,
                child: IgnorePointer(
                  child: Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.purpleContainer.withValues(alpha: 0.16),
                    ),
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Column(
                  children: <Widget>[
                    // ─── Contextual Sub-page Top App Bar ──────────────────────
                    _PortalTopAppBar(
                      isSaved: quest.isSaved,
                      onBack: () => Navigator.of(context).maybePop(),
                      onToggleSave: () =>
                          widget.repository.toggleQuestSaved(quest.id),
                      onShare: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: AppColors.elevatedSurface,
                            behavior: SnackBarBehavior.floating,
                            content: Text(
                              'Shared "${quest.title}" coordinates to party log.',
                              style: AppTypography.label,
                            ),
                          ),
                        );
                      },
                    ),

                    // ─── Main Scrollable Briefing Content ─────────────────────
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(
                          16.0,
                          10.0,
                          16.0,
                          124.0,
                        ),
                        children: <Widget>[
                          // 1. Hero Quest Banner Illustration (224px)
                          _PortalHeroBanner(
                            quest: quest,
                            onCompassTap: () =>
                                _handleGpsCheckIn(context, quest),
                          ),
                          const SizedBox(height: 14),

                          // 2. Active Discovery Node + GPS Synchronized + Headline
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Expanded(
                                child: Row(
                                  children: <Widget>[
                                    const Icon(
                                      Icons.stars_rounded,
                                      size: 16,
                                      color: AppColors.amberAccent,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        quest.nodeCode,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.label.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: InkWell(
                                  onTap: widget.repository.isFetchingLocation
                                      ? null
                                      : () => _handleGpsCheckIn(context, quest),
                                  borderRadius: AppDecorations.borderRadiusPill,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.surfaceHigh,
                                      borderRadius:
                                          AppDecorations.borderRadiusPill,
                                      border: Border.all(
                                        color: AppColors.mintAccent.withValues(
                                          alpha: 0.28,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        if (widget
                                            .repository
                                            .isFetchingLocation)
                                          const Padding(
                                            padding: EdgeInsets.only(right: 5),
                                            child: SizedBox(
                                              width: 10,
                                              height: 10,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 1.6,
                                                color: AppColors.mintAccent,
                                              ),
                                            ),
                                          )
                                        else
                                          const Padding(
                                            padding: EdgeInsets.only(right: 4),
                                            child: Icon(
                                              Icons.my_location_rounded,
                                              size: 11,
                                              color: AppColors.mintAccent,
                                            ),
                                          ),
                                        Flexible(
                                          child: Text(
                                            widget
                                                        .repository
                                                        .lastLocationResult
                                                        ?.isSuccess ==
                                                    true
                                                ? (widget.repository
                                                              .distanceToQuestMeters(
                                                                quest,
                                                              ) !=
                                                          null
                                                      ? 'GPS • ${widget.repository.formatDistanceToQuest(quest)}'
                                                      : 'GPS: ${widget.repository.lastLocationResult!.formattedCoordinates}')
                                                : (quest.isGpsSynchronized
                                                      ? 'Verify Live GPS'
                                                      : 'Sync Device GPS'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.labelSm
                                                .copyWith(
                                                  color: AppColors.mintAccent,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            quest.title,
                            style: AppTypography.pageTitle.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                          const SizedBox(height: 14),

                          // 3. 2x2 Bento Key Stat Grid (MetricCard)
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: MetricCard(
                                  icon: Icons.schedule_rounded,
                                  label: 'Estimated Duration',
                                  value: '${quest.durationMinutes} Min',
                                  subtitle: quest.durationSubtitle,
                                  iconColor: AppColors.mintAccent,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: MetricCard(
                                  icon: Icons.local_fire_department_rounded,
                                  label: 'Difficulty',
                                  value: quest.difficulty.label,
                                  subtitle: quest.difficultySubtitle,
                                  iconColor: AppColors.amberAccent,
                                  valueColor: AppColors.amberAccent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: MetricCard(
                                  icon: Icons.self_improvement_rounded,
                                  label: 'Discipline',
                                  value: quest.disciplineTag,
                                  subtitle: quest.disciplineSubtitle,
                                  iconColor: AppColors.purpleSoft,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: MetricCard(
                                  icon: Icons.military_tech_rounded,
                                  label: 'Reward Pack',
                                  value: '+${quest.xpReward} XP',
                                  subtitle: quest.bonusReward,
                                  subtitleIcon: Icons.token_rounded,
                                  iconColor: AppColors.amberAccent,
                                  valueColor: AppColors.amberAccent,
                                  subtitleColor: AppColors.mintAccent,
                                  glowType: GlassGlowType.mint,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // 4. Mission Briefing Narrative Card
                          GlassContainer(
                            backgroundColor: AppColors.surfaceContainer
                                .withValues(alpha: 0.78),
                            borderRadius: AppDecorations.radiusMd,
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.only(bottom: 10.0),
                                  decoration: BoxDecoration(
                                    border: Border(
                                      bottom: BorderSide(
                                        color: AppColors.outlineVariant
                                            .withValues(alpha: 0.28),
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          const Icon(
                                            Icons.auto_stories_outlined,
                                            size: 20,
                                            color: AppColors.mintAccent,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Mission Briefing',
                                            style: AppTypography.heading
                                                .copyWith(
                                                  color: AppColors.onSurface,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ],
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: const BoxDecoration(
                                          color: AppColors.surfaceHighest,
                                          borderRadius: BorderRadius.all(
                                            Radius.circular(5),
                                          ),
                                        ),
                                        child: Text(
                                          quest.scoutNoteCode,
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  quest.briefing,
                                  style: AppTypography.body.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                    height: 1.5,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: <Widget>[
                                    const Icon(
                                      Icons.wb_twilight_rounded,
                                      size: 16,
                                      color: AppColors.amberAccent,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        quest.optimalPeriod,
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.amberAccent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // 5. Field Objectives Checklist + Simulation Controls
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Expanded(
                                child: Row(
                                  children: <Widget>[
                                    const Icon(
                                      Icons.checklist_rounded,
                                      size: 20,
                                      color: AppColors.mintAccent,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        'Field Objectives',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.heading.copyWith(
                                          color: AppColors.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (!quest.allObjectivesCompleted)
                                    TextButton.icon(
                                      onPressed: () =>
                                          _toggleTimerSimulation(quest),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      icon: Icon(
                                        _isSimulatingTimer
                                            ? Icons.pause_circle_filled_rounded
                                            : Icons.timer_outlined,
                                        size: 14,
                                        color: AppColors.purpleSoft,
                                      ),
                                      label: Text(
                                        _isSimulatingTimer
                                            ? 'Pause'
                                            : 'Start Timer',
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.purpleSoft,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${quest.completedObjectivesCount}/${quest.objectives.length} Complete',
                                    style: AppTypography.labelSm.copyWith(
                                      color: AppColors.mintAccent,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ...quest.objectives.map((FieldObjective obj) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10.0),
                              child: ObjectiveItem(
                                key: Key('objective-${obj.id}'),
                                objective: obj,
                                onTap: obj.status == ObjectiveStatus.locked
                                    ? null
                                    : () {
                                        if (obj.isJournalObjective &&
                                            !obj.isCompleted) {
                                          _handleInscribeChronicle(
                                            context,
                                            quest,
                                          );
                                          return;
                                        }
                                        if (obj.requiresGpsVerification &&
                                            !obj.isGpsVerified &&
                                            !obj.isCompleted) {
                                          _handleGpsCheckIn(context, quest);
                                          return;
                                        }
                                        if (obj.remainingSeconds > 0) {
                                          _toggleTimerSimulation(quest);
                                          return;
                                        }
                                        if (!obj.isCompleted) {
                                          if (_isSimulatingTimer) {
                                            _stopTimerSimulation();
                                          }
                                          widget.repository
                                              .updateObjectiveProgress(
                                                questId: quest.id,
                                                objectiveId: obj.id,
                                                progress: 1.0,
                                                remainingSeconds: 0,
                                                status:
                                                    ObjectiveStatus.completed,
                                              );
                                        }
                                      },
                              ),
                            );
                          }),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () =>
                                  _handleInscribeChronicle(context, quest),
                              icon: const Icon(
                                Icons.edit_note_rounded,
                                size: 18,
                                color: AppColors.mintAccent,
                              ),
                              label: Text(
                                'Inscribe Field Journal Entry',
                                style: AppTypography.label.copyWith(
                                  color: AppColors.mintAccent,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // 6. Required Artifacts Mini-Rail
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.backpack_outlined,
                                    size: 19,
                                    color: AppColors.mintAccent,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Required Artifacts',
                                    style: AppTypography.heading.copyWith(
                                      color: AppColors.onSurface,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                'Equipped ${quest.equippedArtifactsCount}/${quest.requiredArtifacts.length}',
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: quest.requiredArtifacts.map((
                                RequiredArtifact artifact,
                              ) {
                                return Padding(
                                  padding: const EdgeInsets.only(right: 10.0),
                                  child: ArtifactTile(
                                    artifact: artifact,
                                    onTap: () => widget.repository
                                        .toggleRequiredArtifact(
                                          quest.id,
                                          artifact.id,
                                        ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ─── Sticky Bottom Action Bar ─────────────────────────────────
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _PortalBottomActionBar(
                  quest: quest,
                  onToggleSave: () =>
                      widget.repository.toggleQuestSaved(quest.id),
                  onEnterPortal: () => _handleEnterPortal(context, quest),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PortalTopAppBar extends StatelessWidget {
  const _PortalTopAppBar({
    required this.isSaved,
    required this.onBack,
    required this.onToggleSave,
    required this.onShare,
  });

  final bool isSaved;
  final VoidCallback onBack;
  final VoidCallback onToggleSave;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.86),
        border: Border(
          bottom: BorderSide(
            color: AppColors.outlineVariant.withValues(alpha: 0.28),
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Semantics(
            button: true,
            label: 'Go Back',
            child: InkWell(
              onTap: onBack,
              borderRadius: AppDecorations.borderRadiusMd,
              child: Container(
                width: 42,
                height: 42,
                decoration: AppDecorations.iconButtonDecoration(),
                child: const Icon(
                  Icons.arrow_back_rounded,
                  size: 20,
                  color: AppColors.mintAccent,
                ),
              ),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Quest Portal',
                style: AppTypography.heading.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                'SIDEQUEST REALM',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.mintAccent,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Semantics(
                button: true,
                label: isSaved ? 'Remove Bookmark' : 'Bookmark Quest',
                child: InkWell(
                  onTap: onToggleSave,
                  borderRadius: AppDecorations.borderRadiusMd,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: AppDecorations.iconButtonDecoration(),
                    child: Icon(
                      isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      size: 20,
                      color: isSaved
                          ? AppColors.mintAccent
                          : AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Semantics(
                button: true,
                label: 'Share Quest',
                child: InkWell(
                  onTap: onShare,
                  borderRadius: AppDecorations.borderRadiusMd,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: AppDecorations.iconButtonDecoration(),
                    child: const Icon(
                      Icons.share_outlined,
                      size: 19,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PortalHeroBanner extends StatelessWidget {
  const _PortalHeroBanner({required this.quest, required this.onCompassTap});

  final Quest quest;
  final VoidCallback onCompassTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        borderRadius: AppDecorations.borderRadiusMd,
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.35),
        ),
        boxShadow: AppDecorations.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          // Shrine artwork or rich custom-painted shrine scene
          if (quest.bannerAssetPath != null &&
              quest.bannerAssetPath!.isNotEmpty)
            Image.asset(
              quest.bannerAssetPath!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const _WhisperingShrineArtwork(),
            )
          else
            const _WhisperingShrineArtwork(),

          // Vignette overlays
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  AppColors.background.withValues(alpha: 0.25),
                  AppColors.background.withValues(alpha: 0.35),
                  AppColors.background.withValues(alpha: 0.94),
                ],
                stops: const <double>[0.0, 0.55, 1.0],
              ),
            ),
          ),

          // Top-left floating pills: "Epic Tier" + "Mystic Arcana"
          Positioned(
            top: 12,
            left: 12,
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.purpleContainer.withValues(alpha: 0.85),
                    borderRadius: AppDecorations.borderRadiusPill,
                    border: Border.all(
                      color: AppColors.purpleSoft.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.auto_awesome_rounded,
                        size: 13,
                        color: AppColors.purpleSoft,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        quest.tierLabel,
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.purpleSoft,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4.5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighest.withValues(alpha: 0.85),
                    borderRadius: AppDecorations.borderRadiusPill,
                    border: Border.all(
                      color: AppColors.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    quest.secondaryTag,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.mintAccent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom row: "SANCTUARY RUINS" + "The Whispering Shrine" + Compass Orb
          Positioned(
            left: 12,
            right: 12,
            bottom: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        quest.locationOverline.toUpperCase(),
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.amberAccent,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        quest.bannerTitle,
                        style: AppTypography.heading.copyWith(
                          color: AppColors.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: onCompassTap,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh.withValues(alpha: 0.92),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.mintAccent.withValues(alpha: 0.55),
                      ),
                      boxShadow: AppDecorations.mintGlow(
                        opacity: 0.35,
                        blur: 14,
                      ),
                    ),
                    child: const Icon(
                      Icons.explore_outlined,
                      size: 20,
                      color: AppColors.mintAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WhisperingShrineArtwork extends StatelessWidget {
  const _WhisperingShrineArtwork();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF0B222D),
            Color(0xFF10343B),
            Color(0xFF0D141E),
          ],
        ),
      ),
      child: CustomPaint(painter: _RunicShrineArchPainter()),
    );
  }
}

class _RunicShrineArchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset archCenter = Offset(size.width * 0.5, size.height * 0.52);

    // Central emerald/cyan shrine portal glow
    final Paint portalGlow = Paint()
      ..shader =
          RadialGradient(
            colors: <Color>[
              AppColors.mintAccent.withValues(alpha: 0.42),
              AppColors.emeraldSuccess.withValues(alpha: 0.16),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: archCenter, radius: size.width * 0.35),
          );
    canvas.drawCircle(archCenter, size.width * 0.35, portalGlow);

    // Stone archway silhouette
    final Paint stonePaint = Paint()
      ..color = const Color(0xFF1A2E38)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18.0
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: archCenter, radius: 56),
      3.14159 * 0.85,
      3.14159 * 1.3,
      false,
      stonePaint,
    );

    // Glowing rune ring
    final Paint runeRingPaint = Paint()
      ..color = AppColors.mintBright.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    canvas.drawCircle(archCenter, 44, runeRingPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PortalBottomActionBar extends StatelessWidget {
  const _PortalBottomActionBar({
    required this.quest,
    required this.onToggleSave,
    required this.onEnterPortal,
  });

  final Quest quest;
  final VoidCallback onToggleSave;
  final VoidCallback onEnterPortal;

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(
        16.0,
        12.0,
        16.0,
        bottomInset > 0 ? bottomInset + 8.0 : 16.0,
      ),
      decoration: BoxDecoration(
        color: AppColors.mainSurface.withValues(alpha: 0.96),
        border: Border(
          top: BorderSide(
            color: AppColors.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.surfaceLowest.withValues(alpha: 0.9),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          // Left square secondary "Save" button (56x56)
          Semantics(
            button: true,
            label: quest.isSaved ? 'Saved to Quest Log' : 'Save to Quest Log',
            child: InkWell(
              onTap: onToggleSave,
              borderRadius: AppDecorations.borderRadiusMd,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh.withValues(alpha: 0.92),
                  borderRadius: AppDecorations.borderRadiusMd,
                  border: Border.all(
                    color: quest.isSaved
                        ? AppColors.mintAccent
                        : AppColors.outlineVariant.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      quest.isSaved
                          ? Icons.bookmark_added_rounded
                          : Icons.bookmark_add_outlined,
                      size: 20,
                      color: quest.isSaved
                          ? AppColors.mintAccent
                          : AppColors.onSurfaceVariant,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      quest.isSaved ? 'Saved' : 'Save',
                      style: AppTypography.labelSm.copyWith(
                        fontSize: 9,
                        color: quest.isSaved
                            ? AppColors.mintAccent
                            : AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Right Primary Hero Portal Action Button
          Expanded(
            child: AppButton(
              key: const Key('quest-portal-enter-button'),
              height: 56,
              variant: AppButtonVariant.portalGradient,
              leadingIcon: quest.isCompleted
                  ? Icons.verified_rounded
                  : Icons.auto_awesome_motion_rounded,
              label: quest.isCompleted
                  ? 'PORTAL CONQUERED'
                  : (quest.allObjectivesCompleted
                        ? 'CLAIM +${quest.xpReward} XP'
                        : 'ENTER PORTAL'),
              onPressed: onEnterPortal,
            ),
          ),
        ],
      ),
    );
  }
}

/// Celebration modal matching `Image_1_7abfc0d3.png` ("Quest Complete", "+XP",
/// "Streak increased", and primary purple "Awesome!" button).
class _QuestCompleteCelebrationDialog extends StatelessWidget {
  const _QuestCompleteCelebrationDialog({
    required this.questTitle,
    required this.xpAwarded,
    required this.bonusReward,
    required this.onAwesome,
  });

  final String questTitle;
  final int xpAwarded;
  final String bonusReward;
  final VoidCallback onAwesome;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: GlassContainer(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFF1A1438),
            Color(0xFF111C2D),
            Color(0xFF0A101A),
          ],
        ),
        borderRadius: AppDecorations.radiusXl,
        borderColor: AppColors.amberAccent.withValues(alpha: 0.55),
        glowType: GlassGlowType.gold,
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Gold crest check icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.amberAccent.withValues(alpha: 0.18),
                border: Border.all(color: AppColors.amberAccent, width: 2.0),
                boxShadow: AppDecorations.goldGlow(opacity: 0.45, blur: 20),
              ),
              child: const Icon(
                Icons.verified_rounded,
                size: 30,
                color: AppColors.goldRewards,
              ),
            ),
            const SizedBox(height: 12),
            // Ribbon Banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.purpleAccent.withValues(alpha: 0.45),
                borderRadius: AppDecorations.borderRadiusPill,
                border: Border.all(
                  color: AppColors.purpleSoft.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                'Quest Complete',
                style: AppTypography.heading.copyWith(
                  color: AppColors.primaryText,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              questTitle,
              textAlign: TextAlign.center,
              style: AppTypography.caption.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 18),
            // Large Gold XP Payout ("+350 XP")
            Text(
              '+$xpAwarded xp',
              style: AppTypography.headlineXl.copyWith(
                color: AppColors.goldRewards,
                shadows: <Shadow>[
                  Shadow(
                    color: AppColors.goldRewards.withValues(alpha: 0.55),
                    blurRadius: 18,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Streak increased • $bonusReward',
              textAlign: TextAlign.center,
              style: AppTypography.label.copyWith(color: AppColors.mintAccent),
            ),
            const SizedBox(height: 22),
            // Hero Fox Victory Emblem Pod
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    AppColors.purpleGlowLight.withValues(alpha: 0.35),
                    AppColors.surfaceLowest,
                  ],
                ),
                border: Border.all(
                  color: AppColors.purpleSoft.withValues(alpha: 0.45),
                ),
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                size: 48,
                color: AppColors.amberAccent,
              ),
            ),
            const SizedBox(height: 24),
            AppButton(label: 'Awesome!', onPressed: onAwesome),
          ],
        ),
      ),
    );
  }
}
