import 'package:flutter/material.dart';

import '../../core/utils/color_utils.dart';

/// Flat rectangular "RUNNING" / "STOPPED" indicator — a solid color chip
/// with a border, no soft shadows or gradients, matching the boxy retro
/// aesthetic used across both the mobile screen and the served web UI.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.isRunning});

  final bool isRunning;

  @override
  Widget build(BuildContext context) {
    final color = isRunning ? ColorUtils.success : ColorUtils.offline;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            isRunning ? 'RUNNING' : 'STOPPED',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
