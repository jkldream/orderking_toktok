import 'package:flutter/material.dart';
import 'package:order_king/core/constants/app_colors.dart';
import 'package:order_king/core/constants/app_spacing.dart';

/// 지원 취소·거절처럼 **한 번 물어보는** 동작의 확인 시트.
///
/// `true`면 그대로 진행합니다. (지원·채용 플로우가 같이 씁니다)
Future<bool> showApplicationConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  Color? confirmColor,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => ApplicationConfirmSheet(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      confirmColor: confirmColor,
    ),
  );
  return result ?? false;
}

class ApplicationConfirmSheet extends StatelessWidget {
  const ApplicationConfirmSheet({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.confirmColor,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final Color? confirmColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Text(message, style: textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('취소'),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: ElevatedButton(
                    style: confirmColor == null
                        ? null
                        : ElevatedButton.styleFrom(
                            backgroundColor: confirmColor,
                            foregroundColor: AppColors.textPrimary,
                          ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(confirmLabel),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
