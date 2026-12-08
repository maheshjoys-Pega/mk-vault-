import 'dart:io' as io;

import 'package:archive/archive.dart';
import 'package:authpass/bloc/kdbx/file_source.dart';
import 'package:authpass/bloc/kdbx/file_source_local.dart';
import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:intl/intl.dart';
import 'package:kdbx/kdbx.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;

final _logger = Logger('mk_vault_services');

/// Rolling backups + Excel export for MK Vault.
///
/// Backups live in a "MK Vault Backups" folder next to the vault file and
/// keep the last ten saved versions of the file. They are plain copies of
/// the encrypted KDBX file, so they are exactly as safe as the vault itself.
class MkVaultServices {
  static const int maxBackups = 10;
  static const String backupFolderName = 'MK Vault Backups';

  /// The on-disk file behind a file source, or null when the vault does not
  /// live in a plain local file (cloud sources, in-memory files).
  static io.File? localFileFor(FileSource source) {
    if (source is FileSourceLocal) {
      return io.File(source.file.path);
    }
    return null;
  }

  static io.Directory backupDir(io.File vaultFile) =>
      io.Directory(path.join(vaultFile.parent.path, backupFolderName));

  static String _backupName(io.File vaultFile, DateTime when) {
    final base = path.basenameWithoutExtension(vaultFile.path);
    final stamp = DateFormat('yyyy-MM-dd HHmmss').format(when);
    return '$base $stamp.kdbx';
  }

  /// Copies the current vault file into the backup folder and prunes the
  /// folder back to the newest [maxBackups] copies. Returns the backup
  /// file, or null when there was nothing to copy.
  static Future<io.File?> createBackup(io.File vaultFile) async {
    try {
      if (!vaultFile.existsSync()) {
        return null;
      }
      final dir = backupDir(vaultFile);
      await dir.create(recursive: true);
      final target = io.File(
        path.join(dir.path, _backupName(vaultFile, DateTime.now())),
      );
      await vaultFile.copy(target.path);
      await _prune(dir);
      return target;
    } catch (e, stackTrace) {
      _logger.warning('Creating a vault backup failed.', e, stackTrace);
      return null;
    }
  }

  static Future<void> _prune(io.Directory dir) async {
    final files = await listBackups(dir);
    if (files.length <= maxBackups) {
      return;
    }
    files.sort(
      (a, b) => a.statSync().modified.compareTo(b.statSync().modified),
    );
    for (final extra in files.take(files.length - maxBackups)) {
      try {
        await extra.delete();
      } catch (e) {
        _logger.fine('Unable to delete old backup ${extra.path}: $e');
      }
    }
  }

  /// All backup files in [dir], newest first.
  static Future<List<io.File>> listBackups(io.Directory dir) async {
    if (!dir.existsSync()) {
      return const [];
    }
    final files = <io.File>[];
    await for (final entity in dir.list()) {
      if (entity is io.File && entity.path.endsWith('.kdbx')) {
        files.add(entity);
      }
    }
    files.sort(
      (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
    );
    return files;
  }

  /// Builds the Excel workbook for [entriesByCategory] and writes it next
  /// to the vault file. Returns the written file.
  ///
  /// The workbook is NOT encrypted. The UI warns about that before this is
  /// ever called.
  ///
  /// The .xlsx is written directly (a zip of XML parts, inline strings)
  /// with the `archive` package the app already depends on — the `excel`
  /// package cannot be used because it pins an incompatible `archive`
  /// version.
  static Future<io.File> exportExcel(
    io.File vaultFile,
    Map<String, List<KdbxEntry>> entriesByCategory,
  ) async {
    final bytes = _buildXlsx(entriesByCategory);
    final stamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final out = io.File(
      path.join(vaultFile.parent.path, 'MK Vault Export $stamp.xlsx'),
    );
    await out.writeAsBytes(bytes, flush: true);
    return out;
  }

  static List<int> _buildXlsx(Map<String, List<KdbxEntry>> entriesByCategory) {
    final categories = entriesByCategory.entries.toList();
    if (categories.isEmpty) {
      categories.add(MapEntry('Items', const []));
    }
    final sheetNames = <String>[];
    final taken = <String>{};
    for (final category in categories) {
      final name = _sheetName(category.key, taken);
      taken.add(name);
      sheetNames.add(name);
    }

    final archive = Archive();
    void addPart(String name, String content) {
      archive.addFile(ArchiveFile.string(name, content));
    }

    final contentTypes = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>',
    );
    for (var i = 0; i < sheetNames.length; i++) {
      contentTypes.write(
        '<Override PartName="/xl/worksheets/sheet${i + 1}.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>',
      );
    }
    contentTypes.write('</Types>');
    addPart('[Content_Types].xml', contentTypes.toString());

    addPart(
      '_rels/.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>',
    );

    final workbook = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets>',
    );
    for (var i = 0; i < sheetNames.length; i++) {
      workbook.write(
        '<sheet name="${_xmlEscape(sheetNames[i])}" sheetId="${i + 1}" r:id="rId${i + 1}"/>',
      );
    }
    workbook.write('</sheets></workbook>');
    addPart('xl/workbook.xml', workbook.toString());

    final rels = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">',
    );
    for (var i = 0; i < sheetNames.length; i++) {
      rels.write(
        '<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet${i + 1}.xml"/>',
      );
    }
    rels.write('</Relationships>');
    addPart('xl/_rels/workbook.xml.rels', rels.toString());

    for (var i = 0; i < categories.length; i++) {
      addPart(
        'xl/worksheets/sheet${i + 1}.xml',
        _sheetXml([_headers, for (final e in categories[i].value) _rowFor(e)]),
      );
    }
    return ZipEncoder().encode(archive);
  }

  static String _sheetXml(List<List<String>> rows) {
    final buffer = StringBuffer(
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetData>',
    );
    for (var r = 0; r < rows.length; r++) {
      buffer.write('<row r="${r + 1}">');
      final row = rows[r];
      for (var c = 0; c < row.length; c++) {
        if (row[c].isEmpty) {
          continue;
        }
        buffer.write(
          '<c r="${_columnName(c)}${r + 1}" t="inlineStr">'
          '<is><t xml:space="preserve">${_xmlEscape(row[c])}</t></is></c>',
        );
      }
      buffer.write('</row>');
    }
    buffer.write('</sheetData></worksheet>');
    return buffer.toString();
  }

  static String _columnName(int index) {
    var name = '';
    var value = index + 1;
    while (value > 0) {
      final remainder = (value - 1) % 26;
      name = String.fromCharCode(65 + remainder) + name;
      value = (value - 1) ~/ 26;
    }
    return name;
  }

  static String _xmlEscape(String value) => value
      .replaceAll(
        RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'),
        '',
      )
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static String _sheetName(String category, Set<String> taken) {
    var name = category.replaceAll(RegExp(r'[\\/*?:\[\]]'), ' ').trim();
    if (name.isEmpty) {
      name = 'Items';
    }
    if (name.length > 31) {
      name = name.substring(0, 31);
    }
    var candidate = name;
    var suffix = 2;
    while (taken.contains(candidate)) {
      candidate = '$name $suffix';
      suffix++;
    }
    return candidate;
  }

  static const List<String> _headers = [
    'Title',
    'Type',
    'Username / Email',
    'Password',
    'OTP Secret',
    'Card Number',
    'PIN',
    'Expiry',
    'CVV',
    'Statement Date',
    'Person',
    'Document Type',
    'ID Number',
    'Issued Date',
    'Expiry Date',
    'Name on Document',
    'Recovery Email',
    'Recovery Phone',
    'Recovery Codes',
    'Website',
    'Notes',
    'Updated',
  ];

  static List<String> _rowFor(KdbxEntry entry) {
    String get(KdbxKey key) => mkGet(entry, key);
    final updated = entry.times.lastModificationTime.get();
    return [
      entry.label ?? '',
      mkTypeOf(entry).label,
      get(KdbxKeyCommon.USER_NAME),
      get(KdbxKeyCommon.PASSWORD),
      mkOtpSecret(entry),
      get(MkKeys.cardNumber),
      get(MkKeys.pin),
      get(MkKeys.expiry),
      get(MkKeys.cvv),
      get(MkKeys.statementDate),
      get(MkKeys.person),
      get(MkKeys.documentType),
      get(MkKeys.idNumber),
      get(MkKeys.issuedDate),
      get(MkKeys.expiryDate),
      get(MkKeys.nameOnDocument),
      get(MkKeys.recoveryEmail),
      get(MkKeys.recoveryPhone),
      get(MkKeys.recoveryCodes),
      get(KdbxKeyCommon.URL),
      get(MkKeys.notes),
      updated != null ? DateFormat('yyyy-MM-dd').format(updated) : '',
    ];
  }
}
