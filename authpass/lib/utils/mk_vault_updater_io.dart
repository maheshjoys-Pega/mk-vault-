import 'dart:io';

import 'package:archive/archive.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:string_literal_finder_annotations/string_literal_finder_annotations.dart';

final _logger = Logger('mk_vault_updater');

@NonNls
const _scriptName = 'mkvault-update.ps1';
@NonNls
const _exeName = 'MK Vault.exe';

/// PowerShell helper written next to the staged update. It waits until
/// MK Vault has exited, copies the staged program files over the current
/// installation and relaunches the app.
@NonNls
const _updateScript = r'''
param(
  [Parameter(Mandatory = $true)][string]$Source,
  [Parameter(Mandatory = $true)][string]$Target
)
$ErrorActionPreference = 'Stop'
$exePath = Join-Path $Target 'MK Vault.exe'
for ($i = 0; $i -lt 60; $i++) {
  if (-not (Get-Process -Name 'MK Vault' -ErrorAction SilentlyContinue)) {
    break
  }
  Start-Sleep -Milliseconds 500
}
Start-Sleep -Milliseconds 500
Copy-Item -Path (Join-Path $Source '*') -Destination $Target -Recurse -Force -Exclude 'mkvault-update.ps1'
Start-Process -FilePath $exePath
''';

/// Downloads the MK Vault release zip at [downloadUrl], extracts it to a
/// staging folder and hands over to [_scriptName], then exits this process
/// so the script can swap the program files and relaunch MK Vault.
///
/// Only the folder of the running executable is overwritten. The user's
/// vault file is never part of the release zip and is never touched.
Future<void> mkVaultDownloadAndApplyUpdate(
  Uri downloadUrl, {
  void Function(int received, int total)? onProgress,
}) async {
  final appDir = File(Platform.resolvedExecutable).parent;
  final workDir = await Directory.systemTemp.createTemp('mkvault_update_');
  final zipFile = File(p.join(workDir.path, 'MK-Vault-Windows.zip'));
  final stagingDir = Directory(p.join(workDir.path, 'staging'));
  await stagingDir.create(recursive: true);
  _logger.info('Staging MK Vault update in ${workDir.path}');

  final client = http.Client();
  try {
    final response = await client.send(http.Request('GET', downloadUrl));
    if (response.statusCode != 200) {
      throw HttpException(
        'Update download failed: HTTP ${response.statusCode}',
        uri: downloadUrl,
      );
    }
    final total = response.contentLength ?? -1;
    var received = 0;
    final sink = zipFile.openWrite();
    await for (final chunk in response.stream) {
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, total);
    }
    await sink.close();
  } finally {
    client.close();
  }

  final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());
  final stagingPath = p.normalize(stagingDir.path);
  for (final file in archive) {
    final outPath = p.normalize(p.join(stagingPath, file.name));
    if (!p.isWithin(stagingPath, outPath) && outPath != stagingPath) {
      _logger.warning('Skipping zip entry outside staging: ${file.name}');
      continue;
    }
    if (file.isFile) {
      final outFile = File(outPath);
      await outFile.create(recursive: true);
      await outFile.writeAsBytes(file.content, flush: true);
    } else {
      await Directory(outPath).create(recursive: true);
    }
  }
  if (!await File(p.join(stagingPath, _exeName)).exists()) {
    throw StateError('Downloaded update does not contain $_exeName');
  }

  final scriptFile = File(p.join(stagingPath, _scriptName));
  await scriptFile.writeAsString(_updateScript, flush: true);

  await Process.start(
    'powershell.exe', // NON-NLS
    [
      '-NoProfile', // NON-NLS
      '-ExecutionPolicy', // NON-NLS
      'Bypass', // NON-NLS
      '-WindowStyle', // NON-NLS
      'Hidden', // NON-NLS
      '-File', // NON-NLS
      scriptFile.path,
      stagingPath,
      appDir.path,
    ],
    mode: ProcessStartMode.detached,
  );
  _logger.info('Update staged. Exiting so the updater script can take over.');
  exit(0);
}
