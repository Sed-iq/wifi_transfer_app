// Constructor params are intentionally named without the leading underscore
// (e.g. `networkService`) so callers/binding code reads clearly, while the
// backing fields stay private (`_networkService`) — this trades off against
// `prefer_initializing_formals`, which would require the param names to
// match the private field names exactly.
// ignore_for_file: prefer_initializing_formals

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../data/models/file_entry.dart';
import '../../data/services/file_server_service.dart';
import '../../data/services/filesystem_service.dart';
import '../../data/services/network_service.dart';

/// GetX controller backing the home screen.
///
/// UI-facing reactive state (bind directly in views):
///   - [isServerRunning]  — whether the LAN file server is currently up.
///   - [isBusy]           — true while a start/stop/list operation is in
///                          flight; use to disable buttons / show spinners.
///   - [serverUrl]        — e.g. `http://192.168.1.23:8080`, empty when
///                          stopped.
///   - [themeMode]        — current `ThemeMode` (light/dark); in-memory only
///                          for now, no persistence.
///   - [errorMessage]     — last user-facing error (empty string = none).
///                          Cleared automatically the next time an action
///                          succeeds.
///   - [permissionPermanentlyDenied] — true when Android storage access is
///                          permanently denied/restricted, so the UI should
///                          offer a button that calls [openPermissionSettings]
///                          instead of just retrying.
///   - [currentPath]      — relative path (within the served root) the
///                          directory listing below reflects; empty = root.
///   - [entries]          — the current directory's contents, for an
///                          optional in-app browsing view.
///
/// UI-facing methods:
///   - [toggleServer]     — starts the server if stopped, stops it if
///                          running.
///   - [toggleThemeMode]  — flips between light and dark.
///   - [refreshListing] / [openDirectory] / [navigateUp] — in-app directory
///                          browsing, independent of the server being up
///                          (reads the same served root directly).
class HomeController extends GetxController {
  HomeController({
    required NetworkService networkService,
    required FilesystemService filesystemService,
    required FileServerService fileServerService,
  })  : _networkService = networkService,
        _filesystemService = filesystemService,
        _fileServerService = fileServerService;

  final NetworkService _networkService;
  final FilesystemService _filesystemService;
  final FileServerService _fileServerService;

  final RxBool isServerRunning = false.obs;
  final RxBool isBusy = false.obs;
  final RxString serverUrl = ''.obs;
  final Rx<ThemeMode> themeMode = ThemeMode.light.obs;
  final RxString errorMessage = ''.obs;
  final RxBool permissionPermanentlyDenied = false.obs;
  final RxString currentPath = ''.obs;
  final RxList<FileEntry> entries = <FileEntry>[].obs;

  @override
  void onInit() {
    super.onInit();
    refreshListing();
  }

  @override
  void onClose() {
    // Make sure the socket is released if the controller is disposed while
    // the server is still running (e.g. hot restart in dev).
    _fileServerService.stop();
    super.onClose();
  }

  /// Starts the server if stopped, or stops it if running. Surfaces any
  /// failure (no Wi-Fi, port bind failure) via [errorMessage] rather than
  /// letting it propagate and crash the UI.
  Future<void> toggleServer() async {
    if (isServerRunning.value) {
      await _stopServer();
    } else {
      await _startServer();
    }
  }

  Future<void> _startServer() async {
    if (isBusy.value) return;
    isBusy.value = true;
    errorMessage.value = '';
    try {
      if (!await _ensureStoragePermission()) {
        return;
      }

      final ip = await _networkService.getLocalIPv4Address();
      if (ip == null) {
        errorMessage.value = 'Wi-Fi or a mobile hotspot is required to '
            'share files — other devices need to reach this phone on the '
            'same network, which isn\'t possible over mobile data alone. '
            'Turn on Wi-Fi (or start your phone\'s hotspot) and try again.';
        return;
      }

      await _fileServerService.start();
      final port = _fileServerService.port ?? FileServerService.defaultPort;
      serverUrl.value = 'http://$ip:$port';
      isServerRunning.value = true;
    } on ServerStartException catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = 'Failed to start server: $e';
    } finally {
      isBusy.value = false;
    }
  }

  Future<void> _stopServer() async {
    if (isBusy.value) return;
    isBusy.value = true;
    try {
      await _fileServerService.stop();
      isServerRunning.value = false;
      serverUrl.value = '';
    } catch (e) {
      errorMessage.value = 'Failed to stop server: $e';
    } finally {
      isBusy.value = false;
    }
  }

  /// Ensures storage access is granted before the server starts serving the
  /// device's shared storage. No-op (always succeeds) on iOS, where the
  /// served root is the app's sandboxed Documents directory and needs no
  /// runtime permission.
  ///
  /// On Android this is the actual moment the user sees a permission
  /// prompt — deliberately deferred to "start server" rather than app
  /// launch, since that's the first point the app actually needs the
  /// files.
  Future<bool> _ensureStoragePermission() async {
    if (!Platform.isAndroid) return true;

    permissionPermanentlyDenied.value = false;

    // Android 11+ (API 30+): the real gate is the special "All files
    // access" permission, which opens a system settings screen for this
    // app rather than an in-app dialog — that's expected native behavior.
    var status = await Permission.manageExternalStorage.request();

    if (!status.isGranted) {
      // Either still denied on API 30+, or (on API <30, where
      // MANAGE_EXTERNAL_STORAGE doesn't exist) permission_handler reports
      // it as not-applicable/granted-by-default and never actually
      // prompted — the classic runtime storage permission is the real gate
      // there, so request it explicitly.
      status = await Permission.storage.request();
    }

    if (status.isGranted) {
      return true;
    }

    if (status.isPermanentlyDenied || status.isRestricted) {
      permissionPermanentlyDenied.value = true;
      errorMessage.value = 'Storage access is disabled for Wifi Transfer. '
          'Open Settings and enable "All files access" (or the Storage '
          'permission on older Android) to serve your files, then try '
          'again.';
    } else {
      errorMessage.value = 'Storage access is required to serve your '
          'files. Please allow it and try again.';
    }
    return false;
  }

  /// Opens this app's OS settings screen so the user can manually grant a
  /// permanently-denied/restricted permission. Bound to a button in the
  /// error UI when [permissionPermanentlyDenied] is true.
  Future<void> openPermissionSettings() async {
    await openAppSettings();
  }

  void toggleThemeMode() {
    themeMode.value =
        themeMode.value == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    Get.changeThemeMode(themeMode.value);
  }

  /// Reloads the directory listing for [currentPath]. On Android this is
  /// the first point the in-app browser actually touches shared storage, so
  /// it's also where we make sure storage access has been granted — rather
  /// than let the listing fail with an opaque filesystem error.
  Future<void> refreshListing() async {
    if (!await _ensureStoragePermission()) {
      return;
    }
    try {
      final result =
          await _filesystemService.listDirectory(currentPath.value);
      entries.assignAll(result);
      errorMessage.value = '';
    } on PathTraversalException catch (e) {
      errorMessage.value = e.message;
    } on FileNotFoundException catch (e) {
      errorMessage.value = e.message;
    } catch (e) {
      errorMessage.value = 'Failed to list directory: $e';
    }
  }

  Future<void> openDirectory(String relativePath) async {
    currentPath.value = relativePath;
    await refreshListing();
  }

  Future<void> navigateUp() async {
    if (currentPath.value.isEmpty) return;
    final segments = currentPath.value.split('/')..removeLast();
    currentPath.value = segments.join('/');
    await refreshListing();
  }
}
