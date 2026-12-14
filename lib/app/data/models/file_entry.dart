/// A single entry (file or directory) returned by a directory listing.
///
/// `relativePath` is always relative to the served root and uses forward
/// slashes, regardless of platform — it is what the web UI / API consumers
/// should send back in subsequent `path` query parameters.
class FileEntry {
  final String name;
  final String relativePath;
  final bool isDirectory;
  final int sizeBytes;
  final DateTime modified;

  const FileEntry({
    required this.name,
    required this.relativePath,
    required this.isDirectory,
    required this.sizeBytes,
    required this.modified,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'path': relativePath,
        'isDirectory': isDirectory,
        'size': sizeBytes,
        'modified': modified.toIso8601String(),
      };
}
