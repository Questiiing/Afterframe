import 'package:core/models/profile.dart';
import 'package:flutter/material.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_typography.dart';
import '../../../shared/widgets/color_picker_dialog.dart';
import '../../../shared/utils/color_hex.dart';

/// Returns the entered name and color, or null when cancelled.
class CreateProfileDialog extends StatefulWidget {
  const CreateProfileDialog({super.key});

  static Future<({String name, String color})?> show(
    BuildContext context,
  ) {
    return showDialog<({String name, String color})>(
      context: context,
      builder: (BuildContext context) => const CreateProfileDialog(),
    );
  }

  @override
  State<CreateProfileDialog> createState() => _CreateProfileDialogState();
}

class _CreateProfileDialogState extends State<CreateProfileDialog> {
  final TextEditingController _nameController = TextEditingController();
  String _selectedColor = ProfileColors.values.first;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _isValid => _nameController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {

    return AlertDialog(
      scrollable: true,
      title: const Text('创建档案'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // Name
            Text('名称', style: AppTypography.body),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              controller: _nameController,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText: '名称',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),

            const SizedBox(height: AppSpacing.md),

            // Color
            Text('颜色', style: AppTypography.body),
            const SizedBox(height: AppSpacing.sm),
            _ProfileColorPickerButton(
              color: ColorHex.fromHex(_selectedColor),
              onTap: () async {
                final Color? picked = await ColorPickerDialog.show(
                  context: context,
                  currentColor: ColorHex.fromHex(_selectedColor),
                );
                if (picked == null) return;
                setState(() => _selectedColor = ColorHex.toHex(picked));
              },
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _isValid
              ? () => Navigator.of(context).pop((
                  name: _nameController.text.trim(),
                  color: _selectedColor,
                ))
              : null,
          child: const Text('创建'),
        ),
      ],
    );
  }
}

class _ProfileColorPickerButton extends StatelessWidget {
  const _ProfileColorPickerButton({required this.color, required this.onTap});

  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusXl),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.textPrimary.withAlpha(40),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '颜色',
              style: AppTypography.body.copyWith(color: AppColors.brand),
            ),
          ],
        ),
      ),
    );
  }
}
