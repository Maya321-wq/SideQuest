import 'package:flutter/material.dart';

import '../../../core/data/game_state_repository.dart';
import '../../../core/models/quest.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_chip.dart';
import '../../../core/widgets/glass_container.dart';

/// Validated modal form sheet for creating or editing a custom [Quest].
class QuestFormSheet extends StatefulWidget {
  const QuestFormSheet({
    super.key,
    required this.repository,
    this.existingQuest,
  });

  final GameStateRepository repository;
  final Quest? existingQuest;

  static Future<Quest?> show(
    BuildContext context, {
    required GameStateRepository repository,
    Quest? existingQuest,
  }) {
    return showModalBottomSheet<Quest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) =>
          QuestFormSheet(repository: repository, existingQuest: existingQuest),
    );
  }

  @override
  State<QuestFormSheet> createState() => _QuestFormSheetState();
}

class _QuestFormSheetState extends State<QuestFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _locationController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _durationController;
  late final TextEditingController _xpController;
  late final TextEditingController _bonusController;
  late final TextEditingController _objectiveController;

  late QuestCategory _selectedCategory;
  late QuestDifficulty _selectedDifficulty;
  bool _isSubmitting = false;
  String? _saveError;

  bool get _isEditing => widget.existingQuest != null;

  @override
  void initState() {
    super.initState();
    final Quest? existing = widget.existingQuest;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _locationController = TextEditingController(
      text: existing?.locationName ?? '',
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _durationController = TextEditingController(
      text: (existing?.durationMinutes ?? 20).toString(),
    );
    _xpController = TextEditingController(
      text: (existing?.xpReward ?? 200).toString(),
    );
    _bonusController = TextEditingController(
      text: existing?.bonusReward ?? 'Moonlit Seal',
    );
    _objectiveController = TextEditingController(
      text: (existing != null && existing.objectives.isNotEmpty)
          ? existing.objectives.first.title
          : '',
    );

    _selectedCategory =
        (existing != null && existing.category != QuestCategory.all)
        ? existing.category
        : QuestCategory.mysticGrove;
    _selectedDifficulty = existing?.difficulty ?? QuestDifficulty.moderate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _locationController.dispose();
    _descriptionController.dispose();
    _durationController.dispose();
    _xpController.dispose();
    _bonusController.dispose();
    _objectiveController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final FormState? form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    setState(() {
      _isSubmitting = true;
      _saveError = null;
    });
    try {
      final int duration = int.parse(_durationController.text.trim());
      final int xp = int.parse(_xpController.text.trim());

      Quest resultQuest;
      if (_isEditing) {
        await widget.repository.updateQuest(
          questId: widget.existingQuest!.id,
          title: _titleController.text,
          locationName: _locationController.text,
          description: _descriptionController.text,
          durationMinutes: duration,
          xpReward: xp,
          bonusReward: _bonusController.text,
          category: _selectedCategory,
          difficulty: _selectedDifficulty,
          primaryObjectiveTitle: _objectiveController.text,
        );
        resultQuest = widget.repository.getQuestById(widget.existingQuest!.id);
      } else {
        resultQuest = await widget.repository.createQuest(
          title: _titleController.text,
          locationName: _locationController.text,
          description: _descriptionController.text,
          durationMinutes: duration,
          xpReward: xp,
          bonusReward: _bonusController.text,
          category: _selectedCategory,
          difficulty: _selectedDifficulty,
          primaryObjectiveTitle: _objectiveController.text,
        );
      }

      if (mounted) {
        Navigator.of(context).pop(resultQuest);
      }
    } on StorageException catch (error) {
      if (mounted) {
        setState(() => _saveError = error.message);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final List<QuestCategory> selectableCategories = QuestCategory.values
        .where((QuestCategory c) => c != QuestCategory.all)
        .toList();

    return Padding(
      padding: EdgeInsets.fromLTRB(16.0, 24.0, 16.0, bottomInset + 16.0),
      child: GlassContainer(
        backgroundColor: AppColors.mainSurface,
        borderRadius: AppDecorations.radiusXl,
        borderColor: AppColors.purpleSoft.withValues(alpha: 0.45),
        glowType: GlassGlowType.purple,
        padding: const EdgeInsets.all(20.0),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.82,
          ),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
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
                              Icons.auto_awesome_rounded,
                              size: 20,
                              color: AppColors.amberAccent,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _isEditing
                                    ? 'Edit Custom Quest'
                                    : 'Forge New SideQuest',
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
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Title
                  TextFormField(
                    controller: _titleController,
                    textInputAction: TextInputAction.next,
                    style: AppTypography.bodyLg.copyWith(
                      color: AppColors.onSurface,
                    ),
                    decoration: _decoration(
                      label: 'Quest Title',
                      hint: 'e.g., Sunset Trail Meditation',
                    ),
                    validator: (String? value) {
                      final String text = value?.trim() ?? '';
                      if (text.isEmpty) return 'Quest title is required.';
                      if (text.length < 3) {
                        return 'Title must be at least 3 characters.';
                      }
                      if (text.length > 60) {
                        return 'Title must be 60 characters or fewer.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Location Name
                  TextFormField(
                    controller: _locationController,
                    textInputAction: TextInputAction.next,
                    style: AppTypography.body.copyWith(
                      color: AppColors.onSurface,
                    ),
                    decoration: _decoration(
                      label: 'Location / Landmark',
                      hint: 'e.g., Cedar Grove Overlook',
                    ),
                    validator: (String? value) {
                      final String text = value?.trim() ?? '';
                      if (text.isEmpty) return 'Location is required.';
                      if (text.length < 3) {
                        return 'Location must be at least 3 characters.';
                      }
                      if (text.length > 50) {
                        return 'Location must be 50 characters or fewer.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Description / Briefing
                  TextFormField(
                    controller: _descriptionController,
                    minLines: 2,
                    maxLines: 4,
                    style: AppTypography.body.copyWith(
                      color: AppColors.onSurface,
                    ),
                    decoration: _decoration(
                      label: 'Mission Briefing',
                      hint: 'Describe the real-world expedition or mindful challenge...',
                    ),
                    validator: (String? value) {
                      final String text = value?.trim() ?? '';
                      if (text.isEmpty) return 'Briefing is required.';
                      if (text.length < 10) {
                        return 'Briefing must be at least 10 characters.';
                      }
                      if (text.length > 300) {
                        return 'Briefing must be 300 characters or fewer.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Primary Objective
                  TextFormField(
                    controller: _objectiveController,
                    textInputAction: TextInputAction.next,
                    style: AppTypography.body.copyWith(
                      color: AppColors.onSurface,
                    ),
                    decoration: _decoration(
                      label: 'Primary Field Objective',
                      hint: 'e.g., Walk 20 minutes without checking notifications',
                    ),
                    validator: (String? value) {
                      final String text = value?.trim() ?? '';
                      if (text.isEmpty) {
                        return 'Primary objective is required.';
                      }
                      if (text.length < 5) {
                        return 'Objective must be at least 5 characters.';
                      }
                      if (text.length > 120) {
                        return 'Objective must be 120 characters or fewer.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),

                  // Numeric Duration + XP Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: TextFormField(
                          controller: _durationController,
                          keyboardType: TextInputType.number,
                          style: AppTypography.body.copyWith(
                            color: AppColors.onSurface,
                          ),
                          decoration: _decoration(
                            label: 'Duration (min)',
                            hint: '5–240',
                          ),
                          validator: (String? value) {
                            final String text = value?.trim() ?? '';
                            final int? parsed = int.tryParse(text);
                            if (parsed == null) {
                              return 'Enter whole minutes.';
                            }
                            if (parsed < 5 || parsed > 240) {
                              return 'Must be 5–240 min.';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _xpController,
                          keyboardType: TextInputType.number,
                          style: AppTypography.body.copyWith(
                            color: AppColors.onSurface,
                          ),
                          decoration: _decoration(
                            label: 'XP Reward',
                            hint: '25–1000',
                          ),
                          validator: (String? value) {
                            final String text = value?.trim() ?? '';
                            final int? parsed = int.tryParse(text);
                            if (parsed == null) {
                              return 'Enter valid XP.';
                            }
                            if (parsed < 25 || parsed > 1000) {
                              return 'Must be 25–1000.';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Bonus Loot Tag
                  TextFormField(
                    controller: _bonusController,
                    style: AppTypography.body.copyWith(
                      color: AppColors.onSurface,
                    ),
                    decoration: _decoration(
                      label: 'Bonus Relic / Reward Label',
                      hint: 'e.g., Dew Elixir',
                    ),
                    validator: (String? value) {
                      final String text = value?.trim() ?? '';
                      if (text.isEmpty) {
                        return 'Bonus reward label is required.';
                      }
                      if (text.length < 2 || text.length > 30) {
                        return 'Must be 2–30 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Category Picker
                  Text(
                    'REALM CATEGORY',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: selectableCategories.map((QuestCategory cat) {
                      return AppChip(
                        label: cat.label,
                        leadingIcon: cat.icon,
                        compact: true,
                        accent: AppChipAccent.mint,
                        isSelected: _selectedCategory == cat,
                        onTap: () => setState(() => _selectedCategory = cat),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Difficulty Picker
                  Text(
                    'DIFFICULTY TIER',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: QuestDifficulty.values.map((
                      QuestDifficulty diff,
                    ) {
                      return AppChip(
                        label: diff.label,
                        compact: true,
                        accent: AppChipAccent.gold,
                        isSelected: _selectedDifficulty == diff,
                        onTap: () => setState(() => _selectedDifficulty = diff),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  if (_saveError != null) ...<Widget>[
                    Text(
                      _saveError!,
                      style: AppTypography.caption.copyWith(
                        color: AppColors.errorSoft,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                  ],
                  AppButton(
                    label: _isEditing
                        ? 'Update Quest'
                        : 'Publish to Bounty Board',
                    leadingIcon: Icons.check_circle_outline_rounded,
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _decoration({required String label, required String hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: AppTypography.caption.copyWith(color: AppColors.mintAccent),
      hintStyle: AppTypography.caption.copyWith(color: AppColors.secondaryText),
      filled: true,
      fillColor: AppColors.surfaceLowest.withValues(alpha: 0.72),
      border: OutlineInputBorder(
        borderRadius: AppDecorations.borderRadiusMd,
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppDecorations.borderRadiusMd,
        borderSide: const BorderSide(color: AppColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppDecorations.borderRadiusMd,
        borderSide: const BorderSide(color: AppColors.mintAccent, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppDecorations.borderRadiusMd,
        borderSide: const BorderSide(color: AppColors.rubyDanger),
      ),
    );
  }
}
