import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../data/models/models.dart';

class UpdateInstallException implements Exception {
  final String message;
  const UpdateInstallException(this.message);
  @override
  String toString() => message;
}

/// Downloads a GitHub release asset and hands it to the platform installer.
class UpdateService {
  /// Downloads [release]'s asset for the current platform to the temp folder.
  static Future<File> download(
    ReleaseInfo release, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final url = release.assetUrl;
    final name = release.assetName;
    if (url == null || name == null || url.isEmpty) {
      throw const UpdateInstallException('This release has no downloadable asset for your platform.');
    }
    final dir = await getTemporaryDirectory();
    final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final file = File('${dir.path}${Platform.pathSeparator}zenkai_update_$safeName');
    if (await file.exists()) {
      await file.delete();
    }

    final client = http.Client();
    try {
      final req = http.Request('GET', Uri.parse(url));
      req.headers['User-Agent'] = 'Zenkai-Updater';
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) {
        throw UpdateInstallException('Download failed (HTTP ${res.statusCode}).');
      }
      final total = res.contentLength;
      var received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      if (total != null && total > 0 && received != total) {
        throw const UpdateInstallException('The download was interrupted. Try again.');
      }
      return file;
    } on UpdateInstallException {
      rethrow;
    } on TimeoutException {
      throw const UpdateInstallException('The download timed out. Check your connection and try again.');
    } catch (_) {
      throw const UpdateInstallException('Could not download the update. Check your connection and try again.');
    } finally {
      client.close();
    }
  }

  /// Hands the downloaded file to the platform installer.
  /// Returns a human-readable status message.
  static Future<String> install(ReleaseInfo release, File file) async {
    if (!kIsWeb && (Platform.isAndroid)) {
      final result = await OpenFilex.open(file.path, type: 'application/vnd.android.package-archive');
      if (result.type != ResultType.done) {
        throw UpdateInstallException(
          result.message.isNotEmpty
              ? 'Android could not open the installer: ${result.message}. Allow "Install unknown apps" for Zenkai in system settings and try again.'
              : 'Android could not open the package installer. Allow "Install unknown apps" for Zenkai in system settings and try again.',
        );
      }
      return 'The Android package installer is open. Confirm the install to finish updating Zenkai.';
    }

    if (!kIsWeb && Platform.isWindows) {
      final lower = file.path.toLowerCase();
      if (lower.endsWith('.exe') || lower.endsWith('.msix')) {
        await Process.start(file.path, const [], mode: ProcessStartMode.detached);
        return 'The Zenkai installer has started. Follow its steps to update the application.';
      }
      if (lower.endsWith('.zip')) {
        return _installWindowsZip(file, release);
      }
      throw const UpdateInstallException('This release asset is not supported on Windows.');
    }

    // Other desktop platforms: open the file with the system handler.
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done) {
      throw const UpdateInstallException('Could not open the downloaded update file.');
    }
    return 'The update file has been opened.';
  }

  /// Portable Windows build: extract the zip and replace the running app's
  /// files after it exits, then restart it.
  static Future<String> _installWindowsZip(File zip, ReleaseInfo release) async {
    final exe = Platform.resolvedExecutable;
    final installDir = File(exe).parent.path;
    final temp = await getTemporaryDirectory();
    final extractDir = Directory('${temp.path}${Platform.pathSeparator}zenkai_extract_${DateTime.now().millisecondsSinceEpoch}');
    if (!await extractDir.exists()) {
      await extractDir.create(recursive: true);
    }
    final extract = await Process.run('powershell.exe', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-Command',
      'Expand-Archive -LiteralPath "${zip.path}" -DestinationPath "${extractDir.path}" -Force',
    ]);
    if (extract.exitCode != 0) {
      throw const UpdateInstallException('Could not extract the update archive.');
    }

    // Some archives contain a single top-level folder; find the folder holding Zenkai.exe.
    var sourceDir = extractDir.path;
    final entries = await extractDir.list().toList();
    final dirs = entries.whereType<Directory>().toList();
    final hasExe = entries.whereType<File>().any((f) => f.path.toLowerCase().endsWith('zenkai.exe'));
    if (!hasExe && dirs.length == 1) {
      sourceDir = dirs.first.path;
    }

    final script = File('${temp.path}${Platform.pathSeparator}zenkai_apply_update.ps1');
    final currentPid = pid;
    await script.writeAsString('''
\$ErrorActionPreference = 'Stop'
\$parentPid = $currentPid
\$source = "$sourceDir"
\$target = "$installDir"
try {
  Wait-Process -Id \$parentPid -Timeout 120 -ErrorAction SilentlyContinue
} catch {}
Start-Sleep -Milliseconds 800
robocopy \$source \$target /MIR /NFL /NDL /NJH /NJS /NP /XD "data\\\\flutter_assets" | Out-Null
robocopy "\$source\\\\data\\\\flutter_assets" "\$target\\\\data\\\\flutter_assets" /E /NFL /NDL /NJH /NJS /NP | Out-Null
Start-Process -FilePath (Join-Path \$target "zenkai.exe")
''');
    await Process.start('powershell.exe', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-WindowStyle',
      'Hidden',
      '-File',
      script.path,
    ], mode: ProcessStartMode.detached);
    return 'Update ${release.version} is ready. Close Zenkai now — it will update and restart automatically.';
  }
}
