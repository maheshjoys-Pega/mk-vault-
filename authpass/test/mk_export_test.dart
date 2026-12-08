import 'dart:convert';
import 'dart:io' as io;

import 'package:archive/archive.dart';
import 'package:authpass/utils/mk_vault_services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kdbx/kdbx.dart';
import 'package:path/path.dart' as path;

/// Verifies the Excel export code path end to end: the workbook is a real
/// .xlsx (a zip of XML parts), one sheet per category, and the entry
/// values land in the sheet XML.
void main() {
  test('exportExcel writes a workbook with the entries in it', () async {
    final file = KdbxFormat().create(
      Credentials.composite(ProtectedValue.fromString('asdf'), null),
      'test',
    );
    final root = file.body.rootGroup;
    final group = file.createGroup(parent: root, name: 'Social');
    final entry = KdbxEntry.create(file, group);
    group.addEntry(entry);
    entry.label = 'Gmail — Personal';
    entry.setString(
      KdbxKeyCommon.USER_NAME,
      PlainValue('maheshjoys@gmail.com'),
    );
    entry.setString(
      KdbxKeyCommon.PASSWORD,
      ProtectedValue.fromString('test-password-123'),
    );

    final dir = await io.Directory.systemTemp.createTemp('mk_export_test');
    addTearDown(() => dir.delete(recursive: true));
    final vaultFile = io.File(path.join(dir.path, 'vault.kdbx'));
    await vaultFile.writeAsString('not a real vault, only its path matters');

    final out = await MkVaultServices.exportExcel(vaultFile, {
      'Social': [entry],
    });
    expect(out.existsSync(), isTrue);
    expect(out.path, endsWith('.xlsx'));

    final archive = ZipDecoder().decodeBytes(await out.readAsBytes());
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains('xl/workbook.xml'));
    expect(names, contains('xl/worksheets/sheet1.xml'));

    String part(String name) => utf8.decode(
      archive.files.firstWhere((f) => f.name == name).content as List<int>,
    );
    expect(part('xl/workbook.xml'), contains('Social'));
    final sheet = part('xl/worksheets/sheet1.xml');
    expect(sheet, contains('Gmail — Personal'));
    expect(sheet, contains('maheshjoys@gmail.com'));
    expect(sheet, contains('test-password-123'));
  });
}
