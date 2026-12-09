import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kdbx/kdbx.dart';

void main() {
  group('category-aware Add Item defaults (mkTypeForCategoryName)', () {
    test('Social and OTT categories add logins', () {
      expect(mkTypeForCategoryName('Social'), MkItemType.login);
      expect(mkTypeForCategoryName('OTT'), MkItemType.login);
      expect(mkTypeForCategoryName('social media'), MkItemType.login);
    });

    test('Banking categories add bank cards', () {
      expect(mkTypeForCategoryName('Banking'), MkItemType.card);
      expect(mkTypeForCategoryName('Bank Accounts'), MkItemType.card);
      expect(mkTypeForCategoryName('banking'), MkItemType.card);
    });

    test('ID categories add ID / Govt Records', () {
      expect(mkTypeForCategoryName('IDs & Govt Records'), MkItemType.idDoc);
      expect(mkTypeForCategoryName('Government IDs'), MkItemType.idDoc);
      expect(mkTypeForCategoryName('ID'), MkItemType.idDoc);
    });

    test('key and note categories map to their types', () {
      expect(mkTypeForCategoryName('API Keys'), MkItemType.apiKey);
      expect(mkTypeForCategoryName('SSH Keys'), MkItemType.apiKey);
      expect(mkTypeForCategoryName('Secure Notes'), MkItemType.note);
    });

    test('unmapped categories fall back to the generic chooser', () {
      expect(mkTypeForCategoryName('General'), isNull);
      expect(mkTypeForCategoryName('Work'), isNull);
      expect(mkTypeForCategoryName('Kids'), isNull);
      expect(mkTypeForCategoryName(''), isNull);
      expect(mkTypeForCategoryName(null), isNull);
    });
  });

  group('security score (mkSecurityScore)', () {
    KdbxFile createFile() => KdbxFormat().create(
      Credentials.composite(ProtectedValue.fromString('asdf'), null),
      'test',
    );

    KdbxEntry addEntry(KdbxFile file) {
      final entry = KdbxEntry.create(file, file.body.rootGroup);
      file.body.rootGroup.addEntry(entry);
      return entry;
    }

    test('an empty entry scores zero and reads Weak', () {
      final entry = addEntry(createFile());
      expect(mkSecurityScore(entry), 0);
      expect(mkSecurityLabel(mkSecurityScore(entry)), 'Weak');
    });

    test('a weak password alone scores 15', () {
      final entry = addEntry(createFile());
      entry.setString(
        KdbxKeyCommon.PASSWORD,
        ProtectedValue.fromString('abc'),
      );
      expect(mkSecurityScore(entry), 15);
      expect(mkSecurityLabel(mkSecurityScore(entry)), 'Weak');
    });

    test('a strong password alone scores 60 and reads Fair', () {
      final entry = addEntry(createFile());
      entry.setString(
        KdbxKeyCommon.PASSWORD,
        ProtectedValue.fromString('Str0ng!Passw0rd'),
      );
      expect(mkSecurityScore(entry), 60);
      expect(mkSecurityLabel(mkSecurityScore(entry)), 'Fair');
    });

    test('strong password plus 2FA reads Strong', () {
      final entry = addEntry(createFile());
      entry.setString(
        KdbxKeyCommon.PASSWORD,
        ProtectedValue.fromString('Str0ng!Passw0rd'),
      );
      entry.setString(
        MkKeys.otp,
        ProtectedValue.fromString('JBSWY3DPEHPK3PXP'),
      );
      expect(mkSecurityScore(entry), 90);
      expect(mkSecurityLabel(mkSecurityScore(entry)), 'Strong');
    });

    test('recovery details top the score up to 100', () {
      final entry = addEntry(createFile());
      entry.setString(
        KdbxKeyCommon.PASSWORD,
        ProtectedValue.fromString('Str0ng!Passw0rd'),
      );
      entry.setString(
        MkKeys.otp,
        ProtectedValue.fromString('JBSWY3DPEHPK3PXP'),
      );
      entry.setString(MkKeys.recoveryEmail, PlainValue('a@b.example'));
      entry.setString(MkKeys.recoveryCodes, PlainValue('1111,2222'));
      expect(mkSecurityScore(entry), 100);
    });
  });
}
