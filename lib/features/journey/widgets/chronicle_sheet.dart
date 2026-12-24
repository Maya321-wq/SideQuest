import 'package:flutter/material.dart';

import '../../../core/data/game_state_repository.dart';
import '../../../core/models/chronicle_entry.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/glass_container.dart';
import '../../shared/chronicle_form_sheet.dart';

/// Persisted Field Journal & Hero's Chronicle viewer supporting Create, Read,
/// Update, and Delete operations on [ChronicleEntry] records.
class ChronicleSheet extends StatelessWidget {
  const ChronicleSheet({super.key, required this.repository});

  final GameStateRepository repository;

  static Future<void> show(
    BuildContext context, {
    required GameStateRepository repository,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) =>
          ChronicleSheet(repository: repository),
    );
  }

  String _formatDate(DateTime date) {
    final DateTime local = date.toLocal();
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final String month = months[local.month - 1];
    final String hh = local.hour.toString().padLeft(2, '0');
    final String mm = local.minute.toString().padLeft(2, '0');
    return '$month ${local.day}, $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repository,
      builder: (BuildContext context, Widget? _) {
        final List<ChronicleEntry> entries = repository.chronicleEntries;

        return Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 48.0, 12.0, 16.0),
          child: GlassContainer(
            backgroundColor: AppColors.mainSurface,
            borderRadius: AppDecorations.radiusXl,
            borderColor: AppColors.purpleSoft.withValues(alpha: 0.42),
            glowType: GlassGlowType.purple,
            padding: const EdgeInsets.all(18.0),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.78,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.auto_stories_rounded,
                              size: 20,
                              color: AppColors.purpleSoft,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                "Hero's Chronicle",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.heading.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        children: <Widget>[
                          AppButton(
                            label: 'New Entry',
                            leadingIcon: Icons.add_rounded,
                            fullWidth: false,
                            height: 36,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            onPressed: () async {
                              final ChronicleEntry? created =
                                  await ChronicleFormSheet.show(
                                    context,
                                    repository: repository,
                                  );
                              if (created != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Inscribed "${created.title}" into your Chronicle.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: entries.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.symmetric(vertical: 28.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.menu_book_outlined,
                                  size: 38,
                                  color: AppColors.secondaryText,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Your Chronicle Scroll is Empty',
                                  style: AppTypography.cardTitle.copyWith(
                                    color: AppColors.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tap "New Entry" to record a milestone or field revelation.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.caption.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: entries.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (BuildContext context, int index) {
                              final ChronicleEntry entry = entries[index];
                              return Container(
                                padding: const EdgeInsets.all(14.0),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainer,
                                  borderRadius: AppDecorations.borderRadiusMd,
                                  border: Border.all(
                                    color: AppColors.outlineVariant.withValues(
                                      alpha: 0.42,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Row(
                                                children: <Widget>[
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 7,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: AppColors
                                                          .purpleContainer
                                                          .withValues(
                                                            alpha: 0.45,
                                                          ),
                                                      borderRadius:
                                                          AppDecorations
                                                              .borderRadiusPill,
                                                    ),
                                                    child: Text(
                                                      entry.moodTag,
                                                      style: AppTypography
                                                          .labelSm
                                                          .copyWith(
                                                            color: AppColors
                                                                .purpleSoft,
                                                          ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    _formatDate(
                                                      entry.updatedAt,
                                                    ),
                                                    style: AppTypography.labelSm
                                                        .copyWith(
                                                          color: AppColors
                                                              .secondaryText,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                              Text(
                                                entry.title,
                                                style: AppTypography.cardTitle
                                                    .copyWith(
                                                      color:
                                                          AppColors.onSurface,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Edit Entry',
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: AppColors.mintAccent,
                                          ),
                                          onPressed: () async {
                                            final ChronicleEntry? updated =
                                                await ChronicleFormSheet.show(
                                                  context,
                                                  repository: repository,
                                                  existingEntry: entry,
                                                );
                                            if (updated != null &&
                                                context.mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Chronicle entry updated.',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                        ),
                                        IconButton(
                                          tooltip: 'Delete Entry',
                                          icon: const Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: AppColors.errorSoft,
                                          ),
                                          onPressed: () async {
                                            try {
                                              final bool deleted =
                                                  await repository
                                                      .deleteChronicleEntry(
                                                        entry.id,
                                                      );
                                              if (!context.mounted) return;
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    deleted
                                                        ? 'Removed "${entry.title}" from Chronicle.'
                                                        : '"${entry.title}" is no longer in the Chronicle.',
                                                  ),
                                                ),
                                              );
                                            } on StorageException catch (
                                              error
                                            ) {
                                              if (!context.mounted) return;
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    'Could not remove "${entry.title}" from Chronicle: ${error.message}',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      entry.notes,
                                      style: AppTypography.body.copyWith(
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                    if (entry.questTitle != null ||
                                        entry.hasCoordinates) ...<Widget>[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 10,
                                        runSpacing: 4,
                                        children: <Widget>[
                                          if (entry.questTitle != null)
                                            Text(
                                              'Quest: ${entry.questTitle}',
                                              style: AppTypography.labelSm
                                                  .copyWith(
                                                    color:
                                                        AppColors.amberAccent,
                                                  ),
                                            ),
                                          if (entry.hasCoordinates)
                                            Text(
                                              'GPS: ${entry.formattedCoordinates}',
                                              style: AppTypography.labelSm
                                                  .copyWith(
                                                    color: AppColors.mintAccent,
                                                  ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
