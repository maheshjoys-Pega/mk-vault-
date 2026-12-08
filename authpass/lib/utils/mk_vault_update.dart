import 'dart:async';
import 'dart:convert';

import 'package:authpass/utils/constants.dart';
import 'package:authpass/utils/platform.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';
import 'package:string_literal_finder_annotations/string_literal_finder_annotations.dart';

import 'package:authpass/utils/mk_vault_updater_stub.dart'
    if (dart.library.io) 'package:authpass/utils/mk_vault_updater_io.dart';

final _logger = Logger('mk_vault_update');

@NonNls
const _latestReleaseUrl =
    'https://api.github.com/repos/maheshjoys-Pega/mk-vault-/releases/latest';
@NonNls
const _assetName = 'MK-Vault-Windows.zip';

class MkVaultReleaseInfo {
  const MkVaultReleaseInfo({required this.version, required this.downloadUrl});

  final String version;
  final Uri downloadUrl;
}

/// MK Vault's own self-update check (Windows only).
///
/// It asks the GitHub releases API (anonymously, no token) for the latest
/// MK Vault release and compares its tag with [AppConstants.mkVaultVersion].
/// While the repository is private the anonymous request simply finds
/// nothing, so every failure is silent for the automatic check.
class MkVaultUpdateService {
  MkVaultUpdateService._();

  static bool _startupCheckDone = false;

  static bool get isSupported => AuthPassPlatform.isWindows;

  /// Simple semver compare: negative when [a] is older than [b].
  static int compareVersions(String a, String b) {
    List<int> parts(String v) => v
        .split('+')
        .first
        .split('-')
        .first
        .split('.')
        .map((e) => int.tryParse(e) ?? 0)
        .toList();
    final pa = parts(a);
    final pb = parts(b);
    final length = pa.length > pb.length ? pa.length : pb.length;
    for (var i = 0; i < length; i++) {
      final x = i < pa.length ? pa[i] : 0;
      final y = i < pb.length ? pb[i] : 0;
      if (x != y) {
        return x.compareTo(y);
      }
    }
    return 0;
  }

  /// Returns the release info when a newer MK Vault release exists,
  /// otherwise null (also on any error).
  static Future<MkVaultReleaseInfo?> checkForUpdate() async {
    try {
      final response = await http
          .get(
            Uri.parse(_latestReleaseUrl),
            headers: const {
              'Accept': 'application/vnd.github+json', // NON-NLS
              'User-Agent': 'MK Vault', // NON-NLS
            },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        _logger.fine('Update check answered HTTP ${response.statusCode}.');
        return null;
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      var tag = (json['tag_name'] as String? ?? '').trim();
      if (tag.startsWith('v') || tag.startsWith('V')) {
        tag = tag.substring(1);
      }
      if (tag.isEmpty ||
          compareVersions(tag, AppConstants.mkVaultVersion) <= 0) {
        return null;
      }
      final assets = json['assets'] as List<dynamic>? ?? const [];
      for (final asset in assets) {
        final map = asset as Map<String, dynamic>;
        if (map['name'] == _assetName) {
          final url = map['browser_download_url'] as String?;
          if (url != null && url.isNotEmpty) {
            return MkVaultReleaseInfo(
              version: tag,
              downloadUrl: Uri.parse(url),
            );
          }
        }
      }
      _logger.warning('Release $tag has no $_assetName asset.');
      return null;
    } catch (e, stackTrace) {
      _logger.fine('Update check failed.', e, stackTrace);
      return null;
    }
  }

  /// Runs the automatic check once, shortly after app start (Windows only).
  static void scheduleStartupCheck(GlobalKey<NavigatorState> navigatorKey) {
    if (!isSupported || _startupCheckDone) {
      return;
    }
    _startupCheckDone = true;
    unawaited(_runStartupCheck(navigatorKey));
  }

  static Future<void> _runStartupCheck(
    GlobalKey<NavigatorState> navigatorKey,
  ) async {
    await Future<void>.delayed(const Duration(seconds: 6));
    final info = await checkForUpdate();
    if (info == null) {
      return;
    }
    for (var i = 0; i < 50; i++) {
      final context = navigatorKey.currentContext;
      if (context != null && context.mounted) {
        await showUpdateAvailableDialog(context, info);
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    _logger.fine('No navigator context for the update dialog, giving up.');
  }

  /// Manual check, from the app menu or the About dialog.
  static Future<void> checkManually(BuildContext context) async {
    final info = await checkForUpdate();
    if (!context.mounted) {
      return;
    }
    if (info != null) {
      await showUpdateAvailableDialog(context, info);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Check for updates'), // NON-NLS
        content: Text(
          'MK Vault is up to date. (Version ${AppConstants.mkVaultVersion})', // NON-NLS
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'), // NON-NLS
          ),
        ],
      ),
    );
  }

  static Future<void> showUpdateAvailableDialog(
    BuildContext context,
    MkVaultReleaseInfo info,
  ) async {
    final update = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update available'), // NON-NLS
        content: Text(
          'MK Vault ${info.version} is available.\n'
          'You have version ${AppConstants.mkVaultVersion}.', // NON-NLS
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Later'), // NON-NLS
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Update now'), // NON-NLS
          ),
        ],
      ),
    );
    if (update == true && context.mounted) {
      await _UpdateProgressDialog.show(context, info);
    }
  }
}

class _UpdateProgressDialog extends StatefulWidget {
  const _UpdateProgressDialog({required this.info});

  final MkVaultReleaseInfo info;

  static Future<void> show(BuildContext context, MkVaultReleaseInfo info) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _UpdateProgressDialog(info: info),
    );
  }

  @override
  State<_UpdateProgressDialog> createState() => _UpdateProgressDialogState();
}

class _UpdateProgressDialogState extends State<_UpdateProgressDialog> {
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await mkVaultDownloadAndApplyUpdate(
        widget.info.downloadUrl,
        onProgress: (received, total) {
          if (mounted && total > 0) {
            setState(() => _progress = received / total);
          }
        },
      );
      // On success the io implementation exits the app, so the updater
      // script can swap the program files and relaunch MK Vault.
    } catch (e, stackTrace) {
      _logger.warning('Update failed.', e, stackTrace);
      if (mounted) {
        setState(() => _error = e.toString());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Updating MK Vault'), // NON-NLS
      content: _error != null
          ? Text('The update could not be installed.\n$_error') // NON-NLS
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Downloading the update. MK Vault will restart when it is done.', // NON-NLS
                ),
                const SizedBox(height: 16),
                LinearProgressIndicator(value: _progress),
              ],
            ),
      actions: _error == null
          ? null
          : [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'), // NON-NLS
              ),
            ],
    );
  }
}
