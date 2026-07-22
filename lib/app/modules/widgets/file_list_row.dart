import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/utils/color_utils.dart';
import '../../data/models/file_entry.dart';

/// Shared row for a single [FileEntry] in a directory listing — used for the
/// in-app browsing view. Flat, boxy, information-dense: name, kind icon,
/// size, and modified date on one line rather than a spacious Material list
/// tile.
class FileListRow extends StatelessWidget {
  const FileListRow({super.key, required this.entry, this.onTap});

  final FileEntry entry;
  final VoidCallback? onTap;

  static final _dateFormat = DateFormat('yyyy-MM-dd HH:mm');

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? ColorUtils.darkBorder : ColorUtils.lightBorder;
    final primary = isDark ? ColorUtils.primaryDark : ColorUtils.primary;
    final icon = isDark ? ColorUtils.darkIcon : ColorUtils.lightIcon;
    final secondaryText =
        isDark ? ColorUtils.darkTextSecondary : ColorUtils.lightTextSecondary;

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: border, width: 1)),
        ),
        child: Row(
          children: [
            Icon(
              entry.isDirectory ? Icons.folder : Icons.insert_drive_file,
              size: 18,
              color: entry.isDirectory ? primary : icon,
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Text(
                entry.name,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              flex: 1,
              child: Text(
                entry.isDirectory ? '' : _formatSize(entry.sizeBytes),
                textAlign: TextAlign.right,
                style: TextStyle(color: secondaryText, fontSize: 12),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: Text(
                _dateFormat.format(entry.modified),
                textAlign: TextAlign.right,
                style: TextStyle(color: secondaryText, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
