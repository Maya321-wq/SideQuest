import 'package:flutter/material.dart';
import '../../../core/models/field_objective.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/theme/app_typography.dart';

/// Field objective checklist card rendered on the Quest Portal screen
/// (`Image_10_b9c74fc2.png` / `Image_11_1669985a.html`).
///
/// Supports three distinct visual appearances:
/// - [ObjectiveStatus.completed]: Cyan left accent bar, glowing cyan check circle,
///   strikethrough title, "Done" badge, and GPS verification caption.
/// - [ObjectiveStatus.inProgress]: Purple left accent bar, hourglass icon,
///   "In Progress" badge, animated purple progress bar, and remaining timer readout.
/// - [ObjectiveStatus.locked]: Muted dark card (60% opacity), lock icon, and
///   "Locked" badge.
class ObjectiveItem extends StatelessWidget {
  const ObjectiveItem({
    super.key,
    required this.objective,
    this.onTap,
  });

  final FieldObjective objective;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    switch (objective.status) {
      case ObjectiveStatus.completed:
        return _buildCompletedCard();
      case ObjectiveStatus.inProgress:
        return _buildInProgressCard();
      case ObjectiveStatus.locked:
        return _buildLockedCard();
    }
  }

  Widget _buildCompletedCard() {
    return Semantics(
      button: onTap != null,
      label: '${objective.title}, Completed. ${objective.subtitle}',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppDecorations.borderRadiusMd,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer.withValues(alpha: 0.92),
              borderRadius: AppDecorations.borderRadiusMd,
              border: Border.all(
                color: AppColors.mintAccent.withValues(alpha: 0.45),
                width: 1.0,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(width: 4, color: AppColors.mintAccent),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: AppColors.mintAccent,
                              shape: BoxShape.circle,
                              boxShadow: AppDecorations.mintGlow(
                                opacity: 0.35,
                                blur: 10,
                              ),
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: AppColors.onMintDark,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        objective.title,
                                        style: AppTypography.button.copyWith(
                                          color: AppColors.onSurface
                                              .withValues(alpha: 0.82),
                                          fontWeight: FontWeight.w600,
                                          decoration:
                                              TextDecoration.lineThrough,
                                          decorationColor: AppColors.mintAccent
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.mintAccent
                                            .withValues(alpha: 0.14),
                                        borderRadius: const BorderRadius.all(
                                          Radius.circular(5),
                                        ),
                                      ),
                                      child: Text(
                                        'Done',
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.mintAccent,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  objective.subtitle,
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInProgressCard() {
    return Semantics(
      button: onTap != null,
      label:
          '${objective.title}, In Progress, ${objective.percentage} percent complete',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppDecorations.borderRadiusMd,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceHigh.withValues(alpha: 0.92),
              borderRadius: AppDecorations.borderRadiusMd,
              border: Border.all(
                color: AppColors.purpleContainer.withValues(alpha: 0.65),
                width: 1.0,
              ),
              boxShadow: AppDecorations.purpleGlow(
                opacity: 0.30,
                blur: 18,
                offset: Offset.zero,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(width: 4, color: AppColors.purpleSoft),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(top: 1),
                            decoration: BoxDecoration(
                              color: AppColors.purpleContainer
                                  .withValues(alpha: 0.60),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.purpleSoft,
                                width: 1.0,
                              ),
                            ),
                            child: const Icon(
                              Icons.hourglass_top_rounded,
                              size: 14,
                              color: AppColors.purpleSoft,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        objective.title,
                                        style: AppTypography.button.copyWith(
                                          color: AppColors.onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: AppColors.purpleContainer,
                                        borderRadius: BorderRadius.all(
                                          Radius.circular(6),
                                        ),
                                      ),
                                      child: Text(
                                        'In Progress',
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.primaryText,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                // Progress bar track
                                Container(
                                  height: 8,
                                  width: double.infinity,
                                  decoration: const BoxDecoration(
                                    color: AppColors.surfaceLowest,
                                    borderRadius:
                                        AppDecorations.borderRadiusPill,
                                  ),
                                  child: FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: objective.clampedProgress,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        gradient: AppDecorations
                                            .purpleProgressGradient,
                                        borderRadius:
                                            AppDecorations.borderRadiusPill,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        objective.remainingSeconds > 0
                                            ? 'Timer remaining: ${objective.formattedRemainingTime}'
                                            : objective.subtitle,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTypography.labelSm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${objective.percentage}%',
                                      style: AppTypography.labelSm.copyWith(
                                        color: AppColors.purpleSoft,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLockedCard() {
    return Semantics(
      label: '${objective.title}, Locked. ${objective.subtitle}',
      child: Opacity(
        opacity: 0.62,
        child: Container(
          padding: const EdgeInsets.all(14.0),
          decoration: BoxDecoration(
            color: AppColors.mainSurface.withValues(alpha: 0.60),
            borderRadius: AppDecorations.borderRadiusMd,
            border: Border.all(
              color: AppColors.outlineVariant.withValues(alpha: 0.25),
              width: 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.only(top: 1),
                decoration: const BoxDecoration(
                  color: AppColors.surfaceHighest,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_rounded,
                  size: 14,
                  color: AppColors.secondaryText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            objective.title,
                            style: AppTypography.button.copyWith(
                              color: AppColors.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceHighest,
                            borderRadius: BorderRadius.all(Radius.circular(5)),
                          ),
                          child: Text(
                            'Locked',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      objective.subtitle,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
