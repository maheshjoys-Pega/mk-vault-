import 'dart:typed_data';

import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/utils/mk_social_seed.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kdbx/kdbx.dart';

void main() {
  KdbxFile createFile() => KdbxFormat().create(
    Credentials.composite(ProtectedValue.fromString('asdf'), null),
    'test',
  );

  Map<String, Uint8List> fakeIcons() => {
    for (final def in mkSocialDefaults)
      def.iconAsset: Uint8List.fromList(def.title.codeUnits),
  };

  KdbxGroup socialGroup(KdbxFile file) => file.body.rootGroup.groups.firstWhere(
    (g) => (g.name.get() ?? '') == mkSocialGroupName,
  );

  test('seeds the Social category with the four default entries', () {
    final file = createFile();
    final changed = mkEnsureSocialDefaults(file, iconPngByAsset: fakeIcons());
    expect(changed, isTrue);

    final entries = socialGroup(file).getAllEntries();
    expect(entries, hasLength(4));
    final byLabel = {for (final e in entries) e.label: e};
    expect(
      byLabel.keys,
      containsAll(<String>['Facebook', 'Instagram', 'X', 'Gmail']),
    );

    // IDs confirmed for Mahesh are prefilled: Instagram and Gmail from
    // his documents, Facebook from his connected Facebook account.
    expect(
      mkGet(byLabel['Facebook']!, KdbxKeyCommon.USER_NAME),
      'maheshjoyss',
    );
    expect(
      mkGet(byLabel['Instagram']!, KdbxKeyCommon.USER_NAME),
      'maheshhhh_karanam',
    );
    expect(
      mkGet(byLabel['Gmail']!, KdbxKeyCommon.USER_NAME),
      'maheshjoys@gmail.com',
    );
    // No X login ID exists anywhere: left blank.
    expect(mkGet(byLabel['X']!, KdbxKeyCommon.USER_NAME), isEmpty);

    // URLs and brand icons are set, and no password is ever seeded.
    for (final entry in entries) {
      expect(mkGet(entry, KdbxKeyCommon.URL), isNotEmpty);
      expect(entry.customIcon, isNotNull);
      expect(mkGet(entry, KdbxKeyCommon.PASSWORD), isEmpty);
    }
  });

  test('running the seed again changes and duplicates nothing', () {
    final file = createFile();
    expect(mkEnsureSocialDefaults(file, iconPngByAsset: fakeIcons()), isTrue);
    expect(mkEnsureSocialDefaults(file, iconPngByAsset: fakeIcons()), isFalse);
    expect(socialGroup(file).getAllEntries(), hasLength(4));
  });

  test('an existing entry is filled in, never duplicated or overwritten', () {
    final file = createFile();
    final group = file.createGroup(
      parent: file.body.rootGroup,
      name: mkSocialGroupName,
    );
    final instagram = KdbxEntry.create(file, group);
    group.addEntry(instagram);
    instagram.label = 'Instagram';
    final gmail = KdbxEntry.create(file, group);
    group.addEntry(gmail);
    gmail.label = 'Gmail';
    gmail.setString(
      KdbxKeyCommon.USER_NAME,
      PlainValue('MaheshKaranam.Pega@gmail.com'),
    );

    expect(mkEnsureSocialDefaults(file, iconPngByAsset: fakeIcons()), isTrue);
    final entries = socialGroup(file).getAllEntries();
    expect(entries, hasLength(4));
    // The blank username was filled from the defaults ...
    expect(
      mkGet(
        entries.firstWhere((e) => e.label == 'Instagram'),
        KdbxKeyCommon.USER_NAME,
      ),
      'maheshhhh_karanam',
    );
    // ... while the address Mahesh already had is left untouched.
    expect(
      mkGet(
        entries.firstWhere((e) => e.label == 'Gmail'),
        KdbxKeyCommon.USER_NAME,
      ),
      'MaheshKaranam.Pega@gmail.com',
    );
  });
}
