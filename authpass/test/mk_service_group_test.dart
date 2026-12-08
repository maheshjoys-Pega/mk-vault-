import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/utils/mk_service_groups.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kdbx/kdbx.dart';

void main() {
  KdbxFile createFile() => KdbxFormat().create(
    Credentials.composite(ProtectedValue.fromString('asdf'), null),
    'test',
  );

  KdbxEntry addEntry(
    KdbxFile file,
    KdbxGroup group,
    String label, {
    String username = '',
    String url = '',
    MkItemType type = MkItemType.login,
  }) {
    final entry = KdbxEntry.create(file, group);
    group.addEntry(entry);
    entry.label = label;
    if (username.isNotEmpty) {
      entry.setString(KdbxKeyCommon.USER_NAME, PlainValue(username));
    }
    if (url.isNotEmpty) {
      entry.setString(KdbxKeyCommon.URL, PlainValue(url));
    }
    mkSetType(entry, type);
    return entry;
  }

  test('base name, account suffix and host parsing', () {
    expect(mkBaseName('Gmail — Work'), 'Gmail');
    expect(mkBaseName('Gmail'), 'Gmail');
    expect(mkBaseName('  Gmail — Personal '), 'Gmail');
    expect(mkAccountSuffix('Gmail — Work'), 'Work');
    expect(mkAccountSuffix('Gmail'), isNull);
    expect(mkUrlHost('https://mail.google.com/inbox'), 'mail.google.com');
    expect(mkUrlHost('https://www.facebook.com/me'), 'facebook.com');
    expect(mkUrlHost('x.com'), 'x.com');
    expect(mkUrlHost(''), isNull);
  });

  test('same base name in one category groups into one service', () {
    final file = createFile();
    final social = file.createGroup(
      parent: file.body.rootGroup,
      name: 'Social',
    );
    addEntry(file, social, 'Gmail', username: 'a@gmail.com');
    addEntry(file, social, 'Gmail — Work', username: 'b@cox.com');
    addEntry(file, social, 'Gmail — Play', username: 'c@gmail.com');
    addEntry(file, social, 'Facebook', username: 'maheshjoyss');

    final groups = mkServiceGroups(file.body.rootGroup.getAllEntries());
    expect(groups, hasLength(1));
    expect(groups.single.name, 'Gmail');
    expect(groups.single.category, 'Social');
    expect(groups.single.accounts, hasLength(3));
    // Accounts are sorted by their suffix: the plain entry first.
    expect(
      groups.single.accounts.map((e) => e.label),
      ['Gmail', 'Gmail — Play', 'Gmail — Work'],
    );
  });

  test('same website host groups entries with unrelated titles', () {
    final file = createFile();
    final root = file.body.rootGroup;
    addEntry(file, root, 'Personal Mail', url: 'https://mail.google.com');
    addEntry(file, root, 'Work Mail', url: 'https://mail.google.com/inbox');

    final groups = mkServiceGroups(root.getAllEntries());
    expect(groups, hasLength(1));
    expect(groups.single.name, 'mail.google.com');
    expect(groups.single.accounts, hasLength(2));
  });

  test('no grouping across categories, types or for single entries', () {
    final file = createFile();
    final social = file.createGroup(
      parent: file.body.rootGroup,
      name: 'Social',
    );
    final banking = file.createGroup(
      parent: file.body.rootGroup,
      name: 'Banking',
    );
    addEntry(file, social, 'Gmail', username: 'a@gmail.com');
    // Same title, different category: stays separate.
    addEntry(file, banking, 'Gmail', username: 'b@gmail.com');
    // Same title and category, but a bank card: never groups.
    addEntry(file, social, 'Gmail', type: MkItemType.card);

    expect(mkServiceGroups(file.body.rootGroup.getAllEntries()), isEmpty);
  });

  test('known services and account titles look like services', () {
    final file = createFile();
    final social = file.createGroup(
      parent: file.body.rootGroup,
      name: 'Social',
    );
    final gmail = addEntry(file, social, 'Gmail', username: 'a@gmail.com');
    final work = addEntry(file, social, 'RBC — Chequing');
    final plain = addEntry(file, social, 'Library Card');
    final card = addEntry(file, social, 'Gmail', type: MkItemType.card);

    expect(mkIsKnownServiceName('gmail'), isTrue);
    expect(mkIsKnownServiceName('Library'), isFalse);
    expect(mkLooksLikeService(gmail), isTrue);
    expect(mkLooksLikeService(work), isTrue);
    expect(mkLooksLikeService(plain), isFalse);
    expect(mkLooksLikeService(card), isFalse);
  });
}
