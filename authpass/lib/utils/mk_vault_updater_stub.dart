/// Stub for platforms without `dart:io` (web). The real implementation
/// lives in mk_vault_updater_io.dart and is only ever called on Windows.
Future<void> mkVaultDownloadAndApplyUpdate(
  Uri downloadUrl, {
  void Function(int received, int total)? onProgress,
}) async {
  throw UnsupportedError('MK Vault updates are only supported on Windows.');
}
