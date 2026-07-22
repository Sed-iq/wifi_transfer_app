import 'package:flutter/material.dart';

import '../../core/utils/color_utils.dart';
import 'app_button.dart';
import 'bordered_box.dart';

/// Boxy red-bordered container for surfacing [HomeController.errorMessage].
/// Deliberately more than just red text — an actual bordered block so it
/// reads as a distinct "alert" region in the flat/boxy visual language.
///
/// Optionally shows a secondary action button (e.g. "Open Settings" for a
/// permanently-denied permission) below the message when [actionLabel] and
/// [onAction] are both provided.
class ErrorBox extends StatelessWidget {
  const ErrorBox({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final hasAction = actionLabel != null && onAction != null;
    return BorderedBox(
      borderColor: ColorUtils.error,
      backgroundColor: ColorUtils.error.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.warning_amber_rounded,
                  color: ColorUtils.error, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: ColorUtils.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (hasAction) ...[
            const SizedBox(height: 10),
            AppButton(
              label: actionLabel!,
              variant: AppButtonVariant.secondary,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
