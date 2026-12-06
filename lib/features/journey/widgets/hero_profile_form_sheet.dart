import 'package:flutter/material.dart';

import '../../../core/data/game_state_repository.dart';
import '../../../core/models/player_profile.dart';
import '../../../core/services/local_storage_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/glass_container.dart';

/// Validated modal form sheet for editing the hero's identity, map alias,
/// class title, and active story chapter, with an optional realm reset action.
class HeroProfileFormSheet extends StatefulWidget {
  const HeroProfileFormSheet({super.key, required this.repository});

  final GameStateRepository repository;

  static Future<bool?> show(
    BuildContext context, {
    required GameStateRepository repository,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) =>
          HeroProfileFormSheet(repository: repository),
    );
  }

  @override
  State<HeroProfileFormSheet> createState() => _HeroProfileFormSheetState();
}

class _HeroProfileFormSheetState extends State<HeroProfileFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _aliasController;
  late final TextEditingController _classController;
  late final TextEditingController _chapterController;
  bool _isSubmitting = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final PlayerProfile profile = widget.repository.playerProfile;
    _nameController = TextEditingController(text: profile.name);
    _aliasController = TextEditingController(text: profile.mapAlias);
    _classController = TextEditingController(text: profile.classTitle);
    _chapterController = TextEditingController(text: profile.currentChapter);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _aliasController.dispose();
    _classController.dispose();
    _chapterController.dispose();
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
      await widget.repository.updatePlayerProfile(
        name: _nameController.text,
        mapAlias: _aliasController.text,
        classTitle: _classController.text,
        currentChapter: _chapterController.text,
      );
      if (mounted) {
        Navigator.of(context).pop(true);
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

  Future<void> _confirmReset() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: AppColors.mainSurface,
        title: const Text(
          'Reset Realm Progress?',
          style: AppTypography.heading,
        ),
        content: const Text(
          'This will erase saved custom quests, chronicle entries, and XP progress, restoring the default Chapter 3 campaign.',
          style: AppTypography.body,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.rubyDanger),
            child: const Text('Reset Data'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final ScaffoldMessengerState? messenger = mounted
          ? ScaffoldMessenger.maybeOf(context)
          : null;
      setState(() => _saveError = null);
      try {
        await widget.repository.resetAllProgress(rethrowOnFailure: true);
      } on StorageException catch (error) {
        if (mounted) {
          setState(() => _saveError = error.message);
        }
        return;
      }
      if (mounted) {
        Navigator.of(context).pop(false);
        messenger?.showSnackBar(
          const SnackBar(
            content: Text('Realm storage restored to default seed state.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16.0, 20.0, 16.0, bottomInset + 16.0),
      child: GlassContainer(
        backgroundColor: AppColors.mainSurface,
        borderRadius: AppDecorations.radiusXl,
        borderColor: AppColors.mintAccent.withValues(alpha: 0.42),
        glowType: GlassGlowType.purple,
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
                            Icons.shield_rounded,
                            size: 20,
                            color: AppColors.mintAccent,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Edit Hero Identity',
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
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  style: AppTypography.bodyLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                  decoration: _decoration(
                    label: 'Hero Name',
                    hint: 'e.g., Kaelen Swiftwind',
                  ),
                  validator: (String? value) {
                    final String text = value?.trim() ?? '';
                    if (text.isEmpty) return 'Hero name is required.';
                    if (text.length < 2 || text.length > 32) {
                      return 'Name must be 2–32 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _aliasController,
                  textInputAction: TextInputAction.next,
                  style: AppTypography.body.copyWith(
                    color: AppColors.onSurface,
                  ),
                  decoration: _decoration(
                    label: 'Map HUD Alias',
                    hint: 'e.g., Little Fox',
                  ),
                  validator: (String? value) {
                    final String text = value?.trim() ?? '';
                    if (text.isEmpty) return 'Map alias is required.';
                    if (text.length < 2 || text.length > 20) {
                      return 'Alias must be 2–20 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _classController,
                  textInputAction: TextInputAction.next,
                  style: AppTypography.body.copyWith(
                    color: AppColors.onSurface,
                  ),
                  decoration: _decoration(
                    label: 'Class Rank Title',
                    hint: 'e.g., Mystic Scout',
                  ),
                  validator: (String? value) {
                    final String text = value?.trim() ?? '';
                    if (text.isEmpty) return 'Class rank is required.';
                    if (text.length < 3 || text.length > 28) {
                      return 'Class rank must be 3–28 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _chapterController,
                  style: AppTypography.body.copyWith(
                    color: AppColors.onSurface,
                  ),
                  decoration: _decoration(
                    label: 'Active Chapter Subtitle',
                    hint: 'e.g., CHAPTER 3: THE MIST LANDS',
                  ),
                  validator: (String? value) {
                    final String text = value?.trim() ?? '';
                    if (text.isEmpty) return 'Chapter subtitle is required.';
                    if (text.length < 4 || text.length > 45) {
                      return 'Chapter must be 4–45 characters.';
                    }
                    return null;
                  },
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
                  label: 'Save Hero Profile',
                  leadingIcon: Icons.save_rounded,
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
                const SizedBox(height: 10),
                AppButton(
                  label: 'Reset Saved Realm Data',
                  variant: AppButtonVariant.ghost,
                  leadingIcon: Icons.restart_alt_rounded,
                  onPressed: _confirmReset,
                ),
              ],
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
