import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/utils/mk_id_seed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kdbx/kdbx.dart';

void main() {
  KdbxFile createFile() => KdbxFormat().create(
    Credentials.composite(ProtectedValue.fromString('asdf'), null),
    'test',
  );

  List<KdbxEntry> idEntries(KdbxFile file) => file.body.rootGroup
      .getAllEntries()
      .where((e) => mkTypeOf(e) == MkItemType.idDoc)
      .toList();

  test('seeds the five government ID entries with empty number fields', () {
    final file = createFile();
    expect(mkEnsureIdDefaults(file), isTrue);

    final entries = idEntries(file);
    expect(entries, hasLength(5));
    final byType = {
      for (final e in entries) mkGet(e, MkKeys.documentType): e,
    };
    expect(
      byType.keys,
      containsAll(<String>[
        'Driving Licence',
        'Health Card',
        'Aadhaar',
        'PAN Card',
        'Passport',
      ]),
    );
    expect(byType['Driving Licence']!.label, 'Ontario Driving Licence');
    expect(byType['Health Card']!.label, 'Health Card (OHIP)');

    // The hard rule: no ID number is ever seeded.
    for (final entry in entries) {
      expect(mkGet(entry, MkKeys.idNumber), isEmpty);
      expect(entry.getString(MkKeys.idNumber), isNull);
    }
  });

  test('running the seed again changes and duplicates nothing', () {
    final file = createFile();
    expect(mkEnsureIdDefaults(file), isTrue);
    expect(mkEnsureIdDefaults(file), isFalse);
    expect(idEntries(file), hasLength(5));
  });

  test('an entry Mahesh filled in is never duplicated or overwritten', () {
    final file = createFile();
    final root = file.body.rootGroup;
    final passport = KdbxEntry.create(file, root);
    root.addEntry(passport);
    passport.label = 'My Passport';
    mkSetType(passport, MkItemType.idDoc);
    passport.setString(MkKeys.documentType, PlainValue('Passport'));
    passport.setString(
      MkKeys.idNumber,
      ProtectedValue.fromString('REDACTED-TEST-VALUE'),
    );

    expect(mkEnsureIdDefaults(file), isTrue);
    final entries = idEntries(file);
    expect(entries, hasLength(5));
    final kept = entries.singleWhere(
      (e) => mkGet(e, MkKeys.documentType) == 'Passport',
    );
    expect(kept.label, 'My Passport');
    expect(mkGet(kept, MkKeys.idNumber), 'REDACTED-TEST-VALUE');
  });
}
