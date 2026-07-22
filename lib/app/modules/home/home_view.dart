import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/utils/color_utils.dart';
import '../widgets/app_button.dart';
import '../widgets/bordered_box.dart';
import '../widgets/error_box.dart';
import '../widgets/file_list_row.dart';
import '../widgets/status_badge.dart';
import 'home_controller.dart';

/// Home screen: server control + status, and a secondary in-app directory
/// browser. Flat/boxy early-2000s-adapted-for-mobile aesthetic — colors
/// only via [ColorUtils], shared widgets for anything reused more than once.
class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  void _copyUrl(BuildContext context, String url) {
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Server address copied'), duration: Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark ? ColorUtils.darkBorder : ColorUtils.lightBorder;
    final secondaryText =
        isDark ? ColorUtils.darkTextSecondary : ColorUtils.lightTextSecondary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wifi Transfer'),
        actions: [
          Obx(
            () => IconButton(
              tooltip: 'Toggle light/dark',
              icon: Icon(
                controller.themeMode.value == ThemeMode.dark
                    ? Icons.light_mode
                    : Icons.dark_mode,
              ),
              onPressed: controller.toggleThemeMode,
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Obx(() => _buildServerCard(context)),
            Obx(() {
              if (controller.errorMessage.value.isEmpty) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: ErrorBox(
                  message: controller.errorMessage.value,
                  actionLabel: controller.permissionPermanentlyDenied.value
                      ? 'Open Settings'
                      : null,
                  onAction: controller.permissionPermanentlyDenied.value
                      ? controller.openPermissionSettings
                      : null,
                ),
              );
            }),
            const SizedBox(height: 10),
            Obx(() => _buildBreadcrumb(context, border, secondaryText)),
            const SizedBox(height: 6),
            Expanded(
              child: BorderedBox(
                padding: EdgeInsets.zero,
                child: Obx(() {
                  if (controller.entries.isEmpty) {
                    return Center(
                      child: Text(
                        'Empty folder',
                        style: TextStyle(color: secondaryText),
                      ),
                    );
                  }
                  return ListView.builder(
                    itemCount: controller.entries.length,
                    itemBuilder: (context, index) {
                      final entry = controller.entries[index];
                      return FileListRow(
                        entry: entry,
                        onTap: entry.isDirectory
                            ? () => controller.openDirectory(
                                  entry.relativePath,
                                )
                            : null,
                      );
                    },
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServerCard(BuildContext context) {
    final running = controller.isServerRunning.value;
    final busy = controller.isBusy.value;
    final url = controller.serverUrl.value;

    return BorderedBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              StatusBadge(isRunning: running),
              AppButton(
                label: running ? 'Stop server' : 'Start server',
                busy: busy,
                onPressed: controller.toggleServer,
              ),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: running ? () => _copyUrl(context, url) : null,
            child: BorderedBox(
              backgroundColor:
                  Theme.of(context).brightness == Brightness.dark
                      ? ColorUtils.darkSurfaceVariant
                      : ColorUtils.lightSurfaceVariant,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      running ? url : 'Server is stopped — no address',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: running
                            ? null
                            : (Theme.of(context).brightness ==
                                    Brightness.dark
                                ? ColorUtils.darkTextSecondary
                                : ColorUtils.lightTextSecondary),
                      ),
                    ),
                  ),
                  if (running)
                    const Icon(Icons.copy, size: 16),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBreadcrumb(
    BuildContext context,
    Color border,
    Color secondaryText,
  ) {
    final path = controller.currentPath.value;
    final label = path.isEmpty ? '/ (root)' : '/$path';

    return Row(
      children: [
        AppButton(
          label: 'Up',
          variant: AppButtonVariant.secondary,
          onPressed: path.isEmpty ? null : controller.navigateUp,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: secondaryText),
          ),
        ),
      ],
    );
  }
}
