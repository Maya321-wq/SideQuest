import 'package:flutter/material.dart';
import '../../../core/models/required_artifact.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/theme/app_typography.dart';

/// Compact equipment/artifact requirement tile rendered in the horizontal rail
/// at the bottom of the Quest Portal screen (`Lantern`, `Rune Compass`, `Field Parchment`).
class ArtifactTile extends StatelessWidget {
  const ArtifactTile({
    super.key,
    required this.artifact,
    this.onTap,
  });

  final RequiredArtifact artifact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool equipped = artifact.isEquipped;
    final Color accentColor = !equipped
        ? AppColors.secondaryText
        : (artifact.useAmberAccent
            ? AppColors.amberAccent
            : AppColors.mintAccent);

    return Semantics(
      button: onTap != null,
      label: '${artifact.name}, ${artifact.statusLabel}',
      child: Opacity(
        opacity: equipped ? 1.0 : 0.72,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: AppDecorations.borderRadiusMd,
            child: Container(
              width: 112,
              padding: const EdgeInsets.all(10.0),
              decoration: BoxDecoration(
                color: equipped
                    ? AppColors.surfaceContainer.withValues(alpha: 0.75)
                    : AppColors.mainSurface.withValues(alpha: 0.45),
                borderRadius: AppDecorations.borderRadiusMd,
                border: Border.all(
                  color: equipped
                      ? AppColors.mintAccent.withValues(alpha: 0.42)
                      : AppColors.outlineVariant.withValues(alpha: 0.25),
                  width: 1.0,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: AppDecorations.borderRadiusSm,
                      border: Border.all(
                        color:
                            AppColors.outlineVariant.withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                    ),
                    child: Icon(
                      artifact.icon,
                      size: 26,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    artifact.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurface,
                      fontWeight:
                          equipped ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    artifact.statusLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTypography.labelSm.copyWith(
                      fontSize: 9,
                      color: equipped
                          ? accentColor
                          : AppColors.onSurfaceVariant,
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
}
