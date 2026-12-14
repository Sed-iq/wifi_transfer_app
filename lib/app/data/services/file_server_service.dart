import 'dart:convert';
import 'dart:io';

import 'package:mime/mime.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import 'filesystem_service.dart';

/// Thrown by [FileServerService.start] when the server fails to bind (e.g.
/// the port is already in use).
class ServerStartException implements Exception {
  final String message;
  const ServerStartException(this.message);

  @override
  String toString() => 'ServerStartException: $message';
}

/// Runs a `shelf`-based HTTP server that exposes the served root (via
/// [FilesystemService]) to other devices on the same LAN.
///
/// Routes
/// ------
/// - `GET /`
///     Placeholder HTML confirming the server is up. The interface-focused
///     agent replaces this with the real browsing/upload web UI.
///
/// - `GET /api/list?path=&lt;relative&gt;`
///     Directory listing as JSON:
///       200: `{"path": "&lt;relative&gt;", "entries": [ {"name", "path",
///             "isDirectory", "size", "modified"}, ... ]}`
///       400: `{"error": "..."}`  (path traversal attempt)
///       404: `{"error": "..."}`  (directory doesn't exist)
///
/// - `GET /download?path=&lt;relative&gt;`
///     Streams the file at `path` with a correct `Content-Type` (via
///     `package:mime`) and `Content-Disposition: attachment` so browsers
///     download rather than render it.
///       200: raw file bytes
///       400: path traversal attempt
///       404: file doesn't exist / is a directory
///
/// - `POST /upload?path=&lt;relative-dir&gt;`
///     Accepts a `multipart/form-data` body (a single file field) and
///     writes each uploaded file under `path` (a directory relative to the
///     served root), preserving the uploaded filename.
///       200: `{"ok": true, "files": ["&lt;relative path written&gt;", ...]}`
///       400: malformed multipart body / path traversal attempt
///
/// Binding: the server always binds to `InternetAddress.anyIPv4` so it is
/// reachable on whichever interface the phone's Wi-Fi is using — the
/// human-facing URL (LAN IP) is supplied by the caller (`network_service`),
/// not derived here.
class FileServerService {
  FileServerService(this._filesystemService);

  final FilesystemService _filesystemService;

  HttpServer? _server;
  static const int defaultPort = 8080;

  bool get isRunning => _server != null;
  int? get port => _server?.port;

  Future<void> start({int port = defaultPort}) async {
    if (_server != null) return; // already running; idempotent

    final router = Router();

    router.get('/', _handleRoot);
    router.get('/api/list', _handleList);
    router.get('/download', _handleDownload);
    router.post('/upload', _handleUpload);

    final handler = const Pipeline()
        .addMiddleware(logRequests())
        .addMiddleware(_jsonErrorMiddleware)
        .addHandler(router.call);

    try {
      _server = await shelf_io.serve(
        handler,
        InternetAddress.anyIPv4,
        port,
      );
      _server!.autoCompress = true;
    } on SocketException catch (e) {
      throw ServerStartException('Failed to bind port $port: ${e.message}');
    }
  }

  /// Stops the server and releases the bound socket. Safe to call even if
  /// the server isn't running.
  Future<void> stop() async {
    final server = _server;
    if (server == null) return;
    await server.close(force: true);
    _server = null;
  }

  // ---------------------------------------------------------------------
  // Route handlers
  // ---------------------------------------------------------------------

  Response _handleRoot(Request request) {
    const html = r'''
<!doctype html>
<html lang="en">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>Wifi Transfer</title>
    <script>
      (function () {
        var saved = null;
        try {
          saved = localStorage.getItem("wt-theme");
        } catch (e) {}
        if (saved === "dark") {
          document.documentElement.setAttribute("data-theme", "dark");
        }
      })();
    </script>
    <style>
      :root {
        --primary: #2f6fed;
        --primary-dark: #5b8def;
        --accent: #00b894;
        --error: #e64c3c;
        --warning: #f5a623;
        --success: #27ae60;
        --offline: #9aa0ac;

        --bg: #f7f8fa;
        --surface: #ffffff;
        --surface-variant: #edeff3;
        --border: #dadee4;
        --text-primary: #1b1e24;
        --text-secondary: #6b7280;
        --icon: #4b5160;
      }

      html[data-theme="dark"] {
        --primary: #5b8def;
        --bg: #121317;
        --surface: #1c1e24;
        --surface-variant: #262933;
        --border: #343842;
        --text-primary: #f2f3f5;
        --text-secondary: #a0a5b1;
        --icon: #c3c7d1;
      }

      * {
        box-sizing: border-box;
      }

      body {
        margin: 0;
        font-family: Tahoma, Verdana, Arial, "Helvetica Neue", sans-serif;
        font-size: 13px;
        background: var(--bg);
        color: var(--text-primary);
      }

      header {
        background: var(--surface);
        border-bottom: 1px solid var(--border);
        padding: 10px 14px;
        display: flex;
        align-items: center;
        justify-content: space-between;
      }

      header h1 {
        font-size: 15px;
        margin: 0;
        font-weight: bold;
      }

      main {
        max-width: 900px;
        margin: 0 auto;
        padding: 12px;
      }

      button,
      .btn {
        font-family: inherit;
        font-size: 12px;
        background: var(--primary);
        color: #ffffff;
        border: 1px solid var(--primary);
        padding: 5px 12px;
        cursor: pointer;
      }

      button.secondary {
        background: transparent;
        color: var(--primary);
      }

      button:disabled {
        opacity: 0.5;
        cursor: default;
      }

      .box {
        background: var(--surface);
        border: 1px solid var(--border);
        padding: 10px;
        margin-bottom: 12px;
      }

      .breadcrumb {
        display: flex;
        align-items: center;
        gap: 8px;
        margin-bottom: 8px;
      }

      .breadcrumb span {
        color: var(--text-secondary);
        overflow-wrap: anywhere;
      }

      table {
        width: 100%;
        border-collapse: collapse;
      }

      th,
      td {
        text-align: left;
        padding: 5px 8px;
        border-bottom: 1px solid var(--border);
        white-space: nowrap;
      }

      th {
        background: var(--surface-variant);
        font-size: 11px;
        text-transform: uppercase;
        color: var(--text-secondary);
      }

      td.name {
        white-space: normal;
        word-break: break-all;
      }

      td.size,
      td.modified,
      th.size,
      th.modified {
        text-align: right;
        color: var(--text-secondary);
        font-size: 12px;
      }

      a.entry-link {
        color: var(--primary);
        text-decoration: none;
        cursor: pointer;
      }

      a.entry-link:hover {
        text-decoration: underline;
      }

      a.download-link {
        color: var(--text-primary);
        text-decoration: none;
      }

      a.download-link:hover {
        text-decoration: underline;
      }

      .icon {
        display: inline-block;
        width: 14px;
        text-align: center;
        margin-right: 4px;
      }

      .folder-icon {
        color: var(--primary);
      }

      .file-icon {
        color: var(--icon);
      }

      .empty-row td {
        text-align: center;
        color: var(--text-secondary);
        padding: 20px;
      }

      .error-box {
        border: 1px solid var(--error);
        background: rgba(230, 76, 60, 0.08);
        color: var(--error);
        padding: 8px 10px;
        margin-bottom: 12px;
        font-weight: bold;
      }

      #dropzone {
        border: 2px dashed var(--border);
        padding: 18px;
        text-align: center;
        color: var(--text-secondary);
        margin-bottom: 8px;
      }

      #dropzone.dragover {
        border-color: var(--primary);
        color: var(--primary);
        background: var(--surface-variant);
      }

      #upload-status {
        font-size: 12px;
        color: var(--text-secondary);
        min-height: 16px;
      }

      #upload-status.error {
        color: var(--error);
      }

      #upload-status.ok {
        color: var(--success);
      }

      #queue-list {
        list-style: none;
        margin: 0;
        padding: 0;
      }

      #queue-list:empty {
        display: none;
      }

      .queue-item {
        display: flex;
        align-items: center;
        justify-content: space-between;
        gap: 8px;
        padding: 5px 8px;
        border-bottom: 1px solid var(--border);
        font-size: 12px;
      }

      .queue-item:last-child {
        border-bottom: none;
      }

      .queue-item-name {
        overflow-wrap: anywhere;
      }

      .queue-item-meta {
        color: var(--text-secondary);
        white-space: nowrap;
      }

      .queue-item-remove {
        background: transparent;
        color: var(--error);
        border: 1px solid var(--error);
        padding: 1px 7px;
      }

      #upload-actions {
        display: flex;
        align-items: center;
        gap: 8px;
        margin-top: 8px;
      }
    </style>
  </head>
  <body>
    <header>
      <h1>Wifi Transfer</h1>
      <button class="secondary" id="theme-toggle" type="button">
        Toggle theme
      </button>
    </header>
    <main>
      <div class="box">
        <div id="dropzone">
          Drag &amp; drop files here to queue them, or choose files below.
          <div style="margin-top: 8px">
            <input type="file" id="file-input" multiple />
          </div>
        </div>
        <ul id="queue-list"></ul>
        <div id="upload-actions">
          <button id="upload-btn" type="button" disabled>Upload</button>
          <button
            class="secondary"
            id="clear-queue-btn"
            type="button"
            disabled
          >
            Clear queue
          </button>
        </div>
        <div id="upload-status"></div>
      </div>

      <div id="error-box" class="error-box" style="display: none"></div>

      <div class="breadcrumb">
        <button class="secondary" id="up-btn" type="button">Up</button>
        <span id="path-label">/ (root)</span>
      </div>

      <div class="box" style="padding: 0">
        <table>
          <thead>
            <tr>
              <th>Name</th>
              <th class="size">Size</th>
              <th class="modified">Modified</th>
            </tr>
          </thead>
          <tbody id="listing-body">
            <tr class="empty-row">
              <td colspan="3">Loading...</td>
            </tr>
          </tbody>
        </table>
      </div>
    </main>

    <script>
      var currentPath = "";

      function formatSize(bytes) {
        if (bytes < 1024) return bytes + " B";
        if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB";
        if (bytes < 1024 * 1024 * 1024) {
          return (bytes / (1024 * 1024)).toFixed(1) + " MB";
        }
        return (bytes / (1024 * 1024 * 1024)).toFixed(1) + " GB";
      }

      function formatDate(iso) {
        var d = new Date(iso);
        if (isNaN(d.getTime())) return iso;
        function pad(n) {
          return n < 10 ? "0" + n : "" + n;
        }
        return (
          d.getFullYear() +
          "-" +
          pad(d.getMonth() + 1) +
          "-" +
          pad(d.getDate()) +
          " " +
          pad(d.getHours()) +
          ":" +
          pad(d.getMinutes())
        );
      }

      function showError(message) {
        var box = document.getElementById("error-box");
        if (!message) {
          box.style.display = "none";
          box.textContent = "";
          return;
        }
        box.style.display = "block";
        box.textContent = message;
      }

      function updateBreadcrumb() {
        var label = document.getElementById("path-label");
        label.textContent = currentPath === "" ? "/ (root)" : "/" + currentPath;
        document.getElementById("up-btn").disabled = currentPath === "";
      }

      function renderEntries(entries) {
        var body = document.getElementById("listing-body");
        body.innerHTML = "";

        if (!entries || entries.length === 0) {
          var emptyRow = document.createElement("tr");
          emptyRow.className = "empty-row";
          var emptyCell = document.createElement("td");
          emptyCell.colSpan = 3;
          emptyCell.textContent = "This folder is empty.";
          emptyRow.appendChild(emptyCell);
          body.appendChild(emptyRow);
          return;
        }

        var sorted = entries.slice().sort(function (a, b) {
          if (a.isDirectory !== b.isDirectory) {
            return a.isDirectory ? -1 : 1;
          }
          return a.name.localeCompare(b.name);
        });

        sorted.forEach(function (entry) {
          var row = document.createElement("tr");

          var nameCell = document.createElement("td");
          nameCell.className = "name";

          var icon = document.createElement("span");
          icon.className =
            "icon " + (entry.isDirectory ? "folder-icon" : "file-icon");
          icon.textContent = entry.isDirectory ? "[D]" : "[F]";
          nameCell.appendChild(icon);

          if (entry.isDirectory) {
            var link = document.createElement("a");
            link.className = "entry-link";
            link.textContent = entry.name;
            link.href = "#";
            link.addEventListener("click", function (ev) {
              ev.preventDefault();
              openDirectory(entry.path);
            });
            nameCell.appendChild(link);
          } else {
            var download = document.createElement("a");
            download.className = "download-link";
            download.textContent = entry.name;
            download.href = "/download?path=" + encodeURIComponent(entry.path);
            nameCell.appendChild(download);
          }
          row.appendChild(nameCell);

          var sizeCell = document.createElement("td");
          sizeCell.className = "size";
          sizeCell.textContent = entry.isDirectory
            ? ""
            : formatSize(entry.size);
          row.appendChild(sizeCell);

          var modifiedCell = document.createElement("td");
          modifiedCell.className = "modified";
          modifiedCell.textContent = formatDate(entry.modified);
          row.appendChild(modifiedCell);

          body.appendChild(row);
        });
      }

      function loadListing(path) {
        var body = document.getElementById("listing-body");
        body.innerHTML =
          '<tr class="empty-row"><td colspan="3">Loading...</td></tr>';

        fetch("/api/list?path=" + encodeURIComponent(path))
          .then(function (response) {
            return response.json().then(function (data) {
              return { ok: response.ok, data: data };
            });
          })
          .then(function (result) {
            if (!result.ok || result.data.error) {
              showError(result.data.error || "Failed to load directory.");
              renderEntries([]);
              return;
            }
            showError("");
            currentPath = result.data.path || "";
            updateBreadcrumb();
            renderEntries(result.data.entries);
          })
          .catch(function (err) {
            showError("Network error while loading directory: " + err.message);
            renderEntries([]);
          });
      }

      function openDirectory(path) {
        loadListing(path);
      }

      function navigateUp() {
        if (currentPath === "") return;
        var segments = currentPath.split("/");
        segments.pop();
        loadListing(segments.join("/"));
      }

      function setUploadStatus(text, kind) {
        var el = document.getElementById("upload-status");
        el.textContent = text;
        el.className = kind ? kind : "";
      }

      // Files picked/dropped by the user sit here, unread, until "Upload"
      // is clicked — nothing touches the network until then.
      var uploadQueue = [];

      function updateQueueButtons() {
        var hasItems = uploadQueue.length > 0;
        document.getElementById("upload-btn").disabled = !hasItems;
        document.getElementById("clear-queue-btn").disabled = !hasItems;
      }

      function renderQueue() {
        var list = document.getElementById("queue-list");
        list.innerHTML = "";

        uploadQueue.forEach(function (file, index) {
          var item = document.createElement("li");
          item.className = "queue-item";

          var name = document.createElement("span");
          name.className = "queue-item-name";
          name.textContent = file.name;
          item.appendChild(name);

          var meta = document.createElement("span");
          meta.className = "queue-item-meta";
          meta.textContent =
            (file.type || "unknown type") + " · " + formatSize(file.size);
          item.appendChild(meta);

          var remove = document.createElement("button");
          remove.className = "queue-item-remove";
          remove.type = "button";
          remove.textContent = "Remove";
          remove.addEventListener("click", function () {
            uploadQueue.splice(index, 1);
            renderQueue();
          });
          item.appendChild(remove);

          list.appendChild(item);
        });

        updateQueueButtons();
      }

      function queueFiles(fileList) {
        if (!fileList || fileList.length === 0) return;
        for (var i = 0; i < fileList.length; i++) {
          uploadQueue.push(fileList[i]);
        }
        renderQueue();
      }

      function clearQueue() {
        uploadQueue = [];
        renderQueue();
      }

      function uploadQueuedFiles() {
        if (uploadQueue.length === 0) return;

        var formData = new FormData();
        uploadQueue.forEach(function (file, index) {
          formData.append("file" + index, file);
        });

        setUploadStatus("Uploading " + uploadQueue.length + " file(s)...", "");
        document.getElementById("upload-btn").disabled = true;

        fetch("/upload?path=" + encodeURIComponent(currentPath), {
          method: "POST",
          body: formData,
        })
          .then(function (response) {
            return response.json().then(function (data) {
              return { ok: response.ok, data: data };
            });
          })
          .then(function (result) {
            if (!result.ok || !result.data.ok) {
              setUploadStatus(
                "Upload failed: " + (result.data.error || "unknown error"),
                "error"
              );
              updateQueueButtons();
              return;
            }
            setUploadStatus(
              "Uploaded " + result.data.files.length + " file(s).",
              "ok"
            );
            clearQueue();
            loadListing(currentPath);
          })
          .catch(function (err) {
            setUploadStatus("Upload failed: " + err.message, "error");
            updateQueueButtons();
          });
      }

      function initTheme() {
        var toggle = document.getElementById("theme-toggle");
        toggle.addEventListener("click", function () {
          var isDark =
            document.documentElement.getAttribute("data-theme") === "dark";
          if (isDark) {
            document.documentElement.removeAttribute("data-theme");
            try {
              localStorage.setItem("wt-theme", "light");
            } catch (e) {}
          } else {
            document.documentElement.setAttribute("data-theme", "dark");
            try {
              localStorage.setItem("wt-theme", "dark");
            } catch (e) {}
          }
        });
      }

      function initUpload() {
        var dropzone = document.getElementById("dropzone");
        var fileInput = document.getElementById("file-input");

        fileInput.addEventListener("change", function () {
          queueFiles(fileInput.files);
          fileInput.value = "";
        });

        ["dragenter", "dragover"].forEach(function (eventName) {
          dropzone.addEventListener(eventName, function (ev) {
            ev.preventDefault();
            ev.stopPropagation();
            dropzone.classList.add("dragover");
          });
        });

        ["dragleave", "drop"].forEach(function (eventName) {
          dropzone.addEventListener(eventName, function (ev) {
            ev.preventDefault();
            ev.stopPropagation();
            dropzone.classList.remove("dragover");
          });
        });

        dropzone.addEventListener("drop", function (ev) {
          var files = ev.dataTransfer ? ev.dataTransfer.files : null;
          queueFiles(files);
        });

        // Prevent the browser from navigating away if a file is dropped
        // outside the dropzone.
        window.addEventListener("dragover", function (ev) {
          ev.preventDefault();
        });
        window.addEventListener("drop", function (ev) {
          ev.preventDefault();
        });
      }

      document.getElementById("up-btn").addEventListener("click", navigateUp);
      document
        .getElementById("upload-btn")
        .addEventListener("click", uploadQueuedFiles);
      document
        .getElementById("clear-queue-btn")
        .addEventListener("click", clearQueue);

      initTheme();
      initUpload();
      loadListing(currentPath);
    </script>
  </body>
</html>
''';
    return Response.ok(html, headers: {'content-type': 'text/html'});
  }

  Future<Response> _handleList(Request request) async {
    final relativePath = request.url.queryParameters['path'];
    try {
      final entries = await _filesystemService.listDirectory(relativePath);
      final body = jsonEncode({
        'path': relativePath ?? '',
        'entries': entries.map((e) => e.toJson()).toList(),
      });
      return Response.ok(body, headers: {'content-type': 'application/json'});
    } on PathTraversalException catch (e) {
      return _jsonError(400, e.message);
    } on FileNotFoundException catch (e) {
      return _jsonError(404, e.message);
    }
  }

  Future<Response> _handleDownload(Request request) async {
    final relativePath = request.url.queryParameters['path'];
    if (relativePath == null || relativePath.isEmpty) {
      return _jsonError(400, 'Missing required "path" query parameter.');
    }

    try {
      final file = await _filesystemService.resolveFile(relativePath);
      if (!await file.exists()) {
        return _jsonError(404, 'File not found: $relativePath');
      }

      final stat = await file.stat();
      if (stat.type == FileSystemEntityType.directory) {
        return _jsonError(400, 'Cannot download a directory.');
      }

      final filename = file.uri.pathSegments.isNotEmpty
          ? file.uri.pathSegments.last
          : 'download';
      final mimeType =
          lookupMimeType(file.path) ?? 'application/octet-stream';

      return Response.ok(
        file.openRead(),
        headers: {
          'content-type': mimeType,
          'content-length': stat.size.toString(),
          'content-disposition': 'attachment; filename="$filename"',
        },
      );
    } on PathTraversalException catch (e) {
      return _jsonError(400, e.message);
    }
  }

  Future<Response> _handleUpload(Request request) async {
    final targetDir = request.url.queryParameters['path'] ?? '';

    final contentType = request.headers['content-type'];
    if (contentType == null || !contentType.contains('multipart/form-data')) {
      return _jsonError(
        400,
        'Expected multipart/form-data with content-type header.',
      );
    }

    final boundary = _extractBoundary(contentType);
    if (boundary == null) {
      return _jsonError(400, 'Missing multipart boundary.');
    }

    final writtenPaths = <String>[];
    try {
      final transformer = MimeMultipartTransformer(boundary);
      final parts =
          request.read().cast<List<int>>().transform(transformer);

      await for (final part in parts) {
        final disposition = part.headers['content-disposition'];
        final filename = _extractFilename(disposition);
        if (filename == null || filename.isEmpty) {
          // Skip non-file form fields (e.g. plain text fields).
          continue;
        }

        final relativeTarget =
            targetDir.isEmpty ? filename : '$targetDir/$filename';
        final file =
            await _filesystemService.writeFile(relativeTarget, part);
        writtenPaths.add(relativeTarget.replaceAll('\\', '/'));
        // ignore: unnecessary_statements
        file.path;
      }
    } on PathTraversalException catch (e) {
      return _jsonError(400, e.message);
    } on FormatException catch (e) {
      return _jsonError(400, 'Malformed multipart upload: ${e.message}');
    } on FileSystemException catch (e) {
      return _jsonError(
        500,
        'Failed to write file: ${e.message}${e.osError != null ? ' (${e.osError})' : ''}',
      );
    }

    if (writtenPaths.isEmpty) {
      return _jsonError(400, 'No file part found in upload.');
    }

    return Response.ok(
      jsonEncode({'ok': true, 'files': writtenPaths}),
      headers: {'content-type': 'application/json'},
    );
  }

  // ---------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------

  /// Ensures any exception that escapes a route handler still produces a
  /// JSON error body instead of shelf's default plain-text
  /// "Internal Server Error" — the web UI always calls `response.json()` on
  /// the result, which throws a confusing "Unexpected token 'I'..." parse
  /// error if the body isn't actually JSON.
  Middleware get _jsonErrorMiddleware => (Handler inner) {
        return (Request request) async {
          try {
            return await inner(request);
          } catch (error) {
            return _jsonError(500, 'Internal server error: $error');
          }
        };
      };

  Response _jsonError(int statusCode, String message) {
    return Response(
      statusCode,
      body: jsonEncode({'error': message}),
      headers: {'content-type': 'application/json'},
    );
  }

  String? _extractBoundary(String contentType) {
    final match =
        RegExp(r'boundary=(.+)$').firstMatch(contentType.replaceAll('"', ''));
    return match?.group(1);
  }

  String? _extractFilename(String? disposition) {
    if (disposition == null) return null;
    final match = RegExp('filename="?([^";]+)"?').firstMatch(disposition);
    return match?.group(1);
  }
}
