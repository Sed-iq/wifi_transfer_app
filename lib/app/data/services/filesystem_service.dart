import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/file_entry.dart';

/// Thrown when a client-supplied path attempts to escape the served root
/// (e.g. via `..` segments) or otherwise resolves outside of it.
class PathTraversalException implements Exception {
  final String message;
  const PathTraversalException(this.message);

  @override
  String toString() => 'PathTraversalException: $message';
}

/// Thrown when a requested path does not exist under the served root.
class FileNotFoundException implements Exception {
  final String message;
  const FileNotFoundException(this.message);

  @override
  String toString() => 'FileNotFoundException: $message';
}

/// Provides safe, sandboxed access to a single root directory on the
/// device's filesystem, for both local reads and the HTTP server.
///
/// Root directory choice
/// ----------------------
/// This app is a file-manager/file-server app: the whole point is to serve
/// the user's *actual* files (Downloads, DCIM, documents, etc.), not just a
/// private sandbox the app created for itself. That means the served root
/// on Android is the shared external storage volume (typically
/// `/storage/emulated/0`), not the app-private external-files directory.
///
/// Serving that broader root requires `MANAGE_EXTERNAL_STORAGE` ("All files
/// access") on API 30+, since Android's scoped storage model otherwise
/// blocks arbitrary cross-app file access. That is a restricted,
/// Play-Store-gated permission — legitimate here because file-manager/
/// file-transfer apps are an explicitly allowed use case for it. See
/// `AndroidManifest.xml` for the manifest declaration and
/// `HomeController._ensureStoragePermission` for the runtime request flow
/// that actually prompts the user for it.
///
/// We derive the shared root from `path_provider`'s
/// `getExternalStorageDirectory()` (e.g.
/// `/storage/emulated/0/Android/data/<package>/files`) by walking up to the
/// `/Android/` segment, rather than hardcoding `/storage/emulated/0`,
/// because that keeps working correctly on devices/emulators that expose a
/// differently-named or secondary storage volume.
///
/// iOS has no equivalent to `MANAGE_EXTERNAL_STORAGE` or shared external
/// storage — its sandbox model does not let third-party apps browse
/// "all files" on the device, full stop. There is no permission that can be
/// requested to unlock that; it isn't something engineering can route
/// around, only a real platform capability gap. So on iOS this service
/// keeps serving the app's Documents directory
/// (`getApplicationDocumentsDirectory()`), which is visible to the user via
/// the Files app when `UIFileSharingEnabled` is set, and is the most
/// permissive legitimate location available to a third-party iOS app.
class FilesystemService {
  Directory? _root;

  /// Resolves and caches the served root directory. Safe to call multiple
  /// times; subsequent calls return the cached value.
  Future<Directory> getRoot() async {
    final cached = _root;
    if (cached != null) return cached;

    Directory? dir;
    if (Platform.isAndroid) {
      dir = await _resolveAndroidSharedStorageRoot();
    }
    // iOS (and any platform where the above returned null) falls back to
    // the app documents directory.
    dir ??= await getApplicationDocumentsDirectory();

    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    _root = dir;
    return dir;
  }

  /// Resolves the shared external storage root (e.g. `/storage/emulated/0`)
  /// by taking the app-private external-files directory (e.g.
  /// `/storage/emulated/0/Android/data/<package>/files`) and trimming
  /// everything from `/Android/` onward.
  ///
  /// Falls back to the app-private directory itself if the expected
  /// `/Android/` segment isn't present (unexpected device layout), so we
  /// never crash — we just end up serving a smaller-than-intended root
  /// rather than an unsafe or nonexistent one.
  Future<Directory?> _resolveAndroidSharedStorageRoot() async {
    final appPrivateDir = await getExternalStorageDirectory();
    if (appPrivateDir == null) return null;

    final normalized = p.normalize(appPrivateDir.path);
    final androidMarker = '${p.separator}Android${p.separator}';
    final markerIndex = normalized.indexOf(androidMarker);
    if (markerIndex == -1) {
      // Unexpected layout — stay safe and fall back rather than guess.
      return appPrivateDir;
    }

    final sharedRootPath = normalized.substring(0, markerIndex);
    if (sharedRootPath.isEmpty) return appPrivateDir;
    return Directory(sharedRootPath);
  }

  /// Resolves a client-supplied relative path (e.g. from an `?path=` query
  /// parameter) against the served root, guaranteeing the result stays
  /// inside the root. Throws [PathTraversalException] if it would not.
  ///
  /// An empty/null `relativePath` resolves to the root itself.
  Future<File> resolveFile(String? relativePath) async {
    final entity = await _resolveEntity(relativePath);
    return File(entity.path);
  }

  Future<Directory> resolveDirectory(String? relativePath) async {
    final entity = await _resolveEntity(relativePath);
    return Directory(entity.path);
  }

  Future<FileSystemEntity> _resolveEntity(String? relativePath) async {
    final root = await getRoot();
    final rootCanonical = p.canonicalize(root.path);

    final normalizedInput = (relativePath ?? '').trim();
    // Reject absolute paths outright — every request must be relative to
    // the served root.
    if (p.isAbsolute(normalizedInput)) {
      throw const PathTraversalException('Absolute paths are not allowed.');
    }

    final joined = p.normalize(p.join(root.path, normalizedInput));
    final joinedCanonical = p.canonicalize(joined);

    final isInsideRoot = joinedCanonical == rootCanonical ||
        p.isWithin(rootCanonical, joinedCanonical);
    if (!isInsideRoot) {
      throw const PathTraversalException(
        'Resolved path escapes the served root directory.',
      );
    }

    return File(joinedCanonical).existsSync()
        ? File(joinedCanonical)
        : Directory(joinedCanonical);
  }

  /// Lists the contents of [relativePath] (relative to the served root),
  /// or the root itself when null/empty.
  ///
  /// Throws [PathTraversalException] for unsafe paths and
  /// [FileNotFoundException] if the target does not exist or is not a
  /// directory.
  Future<List<FileEntry>> listDirectory([String? relativePath]) async {
    final root = await getRoot();
    final target = await resolveDirectory(relativePath);

    if (!await target.exists()) {
      throw FileNotFoundException('Directory not found: $relativePath');
    }

    final entries = <FileEntry>[];
    await for (final entity in target.list(followLinks: false)) {
      try {
        final stat = await entity.stat();
        final isDir = stat.type == FileSystemEntityType.directory;
        final name = p.basename(entity.path);
        final relative = p
            .relative(entity.path, from: root.path)
            .replaceAll(Platform.pathSeparator, '/');

        entries.add(FileEntry(
          name: name,
          relativePath: relative,
          isDirectory: isDir,
          sizeBytes: isDir ? 0 : stat.size,
          modified: stat.modified,
        ));
      } on FileSystemException {
        // Skip entries we can't stat (e.g. broken symlink, race with a
        // concurrent delete) rather than failing the whole listing.
        continue;
      }
    }

    // Directories first, then alphabetical — friendlier for browsing.
    entries.sort((a, b) {
      if (a.isDirectory != b.isDirectory) {
        return a.isDirectory ? -1 : 1;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return entries;
  }

  /// Writes [bytes] to [relativePath] under the served root, creating any
  /// intermediate directories as needed. Throws [PathTraversalException] for
  /// unsafe paths.
  Future<File> writeFile(String relativePath, Stream<List<int>> data) async {
    final root = await getRoot();
    final rootCanonical = p.canonicalize(root.path);

    if (p.isAbsolute(relativePath)) {
      throw const PathTraversalException('Absolute paths are not allowed.');
    }

    final joined = p.normalize(p.join(root.path, relativePath));

    // Canonicalize the parent directory (the file itself may not exist yet,
    // so we can't canonicalize the full path pre-write).
    final parentDir = Directory(p.dirname(joined));
    await parentDir.create(recursive: true);
    final parentCanonical = p.canonicalize(parentDir.path);

    final isInsideRoot = parentCanonical == rootCanonical ||
        p.isWithin(rootCanonical, parentCanonical);
    if (!isInsideRoot) {
      throw const PathTraversalException(
        'Upload target escapes the served root directory.',
      );
    }

    final file = File(p.join(parentDir.path, p.basename(joined)));
    final sink = file.openWrite();
    try {
      await sink.addStream(data);
    } finally {
      await sink.close();
    }
    return file;
  }
}
