import 'package:flutter/material.dart';

import '../../core/utils/color_utils.dart';

/// A flat, boxy container with a visible 1px border instead of Material
/// elevation/shadow — the shared "card" primitive for the early-2000s
/// aesthetic. Every section of the home screen that needs visual grouping
/// should use this rather than a one-off `Container`/`Card`.
class BorderedBox extends StatelessWidget {
  const BorderedBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.borderColor,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Overrides the default (theme-derived) border color, e.g. for an error
  /// state.
  final Color? borderColor;

  /// Overrides the default (theme-derived) background color.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultBorder = isDark ? ColorUtils.darkBorder : ColorUtils.lightBorder;
    final defaultBackground =
        isDark ? ColorUtils.darkSurface : ColorUtils.lightSurface;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? defaultBackground,
        border: Border.all(color: borderColor ?? defaultBorder, width: 1),
      ),
      child: child,
    );
  }
}
