import 'package:flutter/material.dart';

import '../../core/data/game_state_repository.dart';
import '../../core/models/chronicle_entry.dart';
import '../../core/services/local_storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_decorations.dart';
import '../../core/theme/app_typography.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_chip.dart';
import '../../core/widgets/glass_container.dart';

/// Shared validated form sheet for creating or editing a persisted
/// [ChronicleEntry] (used in both Hero's Journey and Quest Portal).
class ChronicleFormSheet extends StatefulWidget {
  const ChronicleFormSheet({
    super.key,
    required this.repository,
    this.existingEntry,
    this.linkedQuestId,
    this.linkedQuestTitle,
  });

  final GameStateRepository repository;
  final ChronicleEntry? existingEntry;
  final String? linkedQuestId;
  final String? linkedQuestTitle;

  static Future<ChronicleEntry?> show(
    BuildContext context, {
    required GameStateRepository repository,
    ChronicleEntry? existingEntry,
    String? linkedQuestId,
    String? linkedQuestTitle,
  }) {
    return showModalBottomSheet<ChronicleEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) => ChronicleFormSheet(
        repository: repository,
        existingEntry: existingEntry,
        linkedQuestId: linkedQuestId,
        linkedQuestTitle: linkedQuestTitle,
      ),
    );
  }

  @override
  State<ChronicleFormSheet> createState() => _ChronicleFormSheetState();
}

class _ChronicleFormSheetState extends State<ChronicleFormSheet> {
  static const List<String> _moodTags = <String>[
    'Discovery',
    'Lore',
    'Victory',
    'Reflection',
  ];

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;
  late String _selectedMood;
  bool _attachGps = true;
  bool _isSubmitting = false;
  String? _saveError;

  bool get _isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(
      text: widget.existingEntry?.title ?? '',
    );
    _notesController = TextEditingController(
      text: widget.existingEntry?.notes ?? '',
    );
    _selectedMood = widget.existingEntry?.moodTag ?? _moodTags.first;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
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
      ChronicleEntry? saved;
      if (_isEditing) {
        await widget.repository.updateChronicleEntry(
          entryId: widget.existingEntry!.id,
          title: _titleController.text,
          notes: _notesController.text,
          moodTag: _selectedMood,
        );
        saved = widget.existingEntry!.copyWith(
          title: _titleController.text.trim(),
          notes: _notesController.text.trim(),
          moodTag: _selectedMood,
        );
      } else {
        saved = await widget.repository.createChronicleEntry(
          title: _titleController.text,
          notes: _notesController.text,
          moodTag: _selectedMood,
          questId: widget.linkedQuestId,
          questTitle: widget.linkedQuestTitle,
          attachLastGps: _attachGps,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(saved);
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
    final bool hasGps =
        widget.repository.lastLocationResult?.isSuccess ?? false;

    return Padding(
      padding: EdgeInsets.fromLTRB(16.0, 16.0, 16.0, bottomInset + 16.0),
      child: GlassContainer(
        backgroundColor: AppColors.mainSurface,
        borderRadius: AppDecorations.radiusXl,
        borderColor: AppColors.mintAccent.withValues(alpha: 0.45),
        glowType: GlassGlowType.mint,
        padding: const EdgeInsets.all(20.0),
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
                            Icons.auto_stories_rounded,
                            size: 20,
                            color: AppColors.mintAccent,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _isEditing
                                  ? 'Edit Chronicle Entry'
                                  : 'Inscribe Field Revelation',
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
                if (widget.linkedQuestTitle != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    'Linked Expedition: ${widget.linkedQuestTitle}',
                    style: AppTypography.caption.copyWith(
                      color: AppColors.amberAccent,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  style: AppTypography.bodyLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                  decoration: _inputDecoration(
                    label: 'Revelation Title',
                    hint: 'e.g., Whispers Beneath the Moss Arch',
                  ),
                  validator: (String? value) {
                    final String trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Enter a title for your field entry.';
                    }
                    if (trimmed.length < 3) {
                      return 'Title must be at least 3 characters.';
                    }
                    if (trimmed.length > 60) {
                      return 'Title must be 60 characters or fewer.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notesController,
                  minLines: 3,
                  maxLines: 5,
                  style: AppTypography.body.copyWith(
                    color: AppColors.onSurface,
                  ),
                  decoration: _inputDecoration(
                    label: 'Field Notes & Observations',
                    hint: 'Describe what you noticed on your journey or shrine reflection...',
                  ),
                  validator: (String? value) {
                    final String trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Field observations cannot be empty.';
                    }
                    if (trimmed.length < 10) {
                      return 'Write at least 10 characters of field notes.';
                    }
                    if (trimmed.length > 400) {
                      return 'Field notes must be 400 characters or fewer.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  'CHRONICLE TAG',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _moodTags.map((String tag) {
                    return AppChip(
                      label: tag,
                      compact: true,
                      accent: AppChipAccent.purple,
                      isSelected: _selectedMood == tag,
                      onTap: () => setState(() => _selectedMood = tag),
                    );
                  }).toList(),
                ),
                if (!_isEditing) ...<Widget>[
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    value: _attachGps,
                    contentPadding: EdgeInsets.zero,
                    activeColor: AppColors.mintAccent,
                    checkColor: AppColors.onMintDark,
                    onChanged: (bool? val) =>
                        setState(() => _attachGps = val ?? true),
                    title: Text(
                      hasGps
                          ? 'Stamp with live GPS (${widget.repository.lastLocationResult!.formattedCoordinates})'
                          : 'Attach GPS coordinates when synced',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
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
                  label: _isEditing ? 'Save Changes' : 'Inscribe in Chronicle',
                  leadingIcon: Icons.check_rounded,
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
  }) {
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
