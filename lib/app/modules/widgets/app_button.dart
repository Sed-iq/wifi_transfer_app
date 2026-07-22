import 'package:flutter/material.dart';

import '../../core/utils/color_utils.dart';

/// Shared flat/boxy button — the single button primitive for this app.
/// No elevation, no rounded corners, a plain filled rectangle (or an
/// outlined rectangle for [AppButtonVariant.secondary]). Handles its own
/// disabled/busy (spinner) states so screens never hand-roll button markup.
enum AppButtonVariant { primary, secondary }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? ColorUtils.primaryDark : ColorUtils.primary;
    final border = isDark ? ColorUtils.darkBorder : ColorUtils.lightBorder;
    final disabled = onPressed == null || busy;

    final isPrimary = variant == AppButtonVariant.primary;
    final background = isPrimary
        ? (disabled ? primary.withValues(alpha: 0.4) : primary)
        : Colors.transparent;
    final foreground = isPrimary
        ? Colors.white
        : (disabled ? border : primary);

    return InkWell(
      onTap: disabled ? null : onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(
            color: isPrimary ? background : (disabled ? border : primary),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy) ...[
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(foreground),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
