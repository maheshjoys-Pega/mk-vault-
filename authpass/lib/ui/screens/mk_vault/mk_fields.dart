import 'package:flutter/material.dart';
import 'package:kdbx/kdbx.dart';
import 'package:string_literal_finder_annotations/string_literal_finder_annotations.dart';

/// MK Vault item model.
///
/// Everything MK Vault adds on top of a stock KDBX entry lives in plain
/// (or protected) string fields, so the vault file stays a standard KDBX
/// database which KeePassXC and friends can still open.
///
/// * The item type is stored in the `MK Type` field.
/// * The favourite flag is stored in the `MK Favorite` field.
/// * The category of an item is simply its top level group in the file.
@NonNls
class MkKeys {
  static final KdbxKey type = KdbxKey('MK Type');
  static final KdbxKey favorite = KdbxKey('MK Favorite');

  static final KdbxKey notes = KdbxKey('Notes');
  static final KdbxKey otp = KdbxKey('otp');
  static final KdbxKey otpAuth = KdbxKeyCommon.OTP;

  static final KdbxKey recoveryEmail = KdbxKey('Recovery Email');
  static final KdbxKey recoveryPhone = KdbxKey('Recovery Phone');
  static final KdbxKey recoveryCodes = KdbxKey('Recovery Codes');

  static final KdbxKey cardNumber = KdbxKey('Card Number');
  static final KdbxKey pin = KdbxKey('PIN');
  static final KdbxKey cvv = KdbxKey('CVV');
  static final KdbxKey expiry = KdbxKey('Expiry');
  static final KdbxKey statementDate = KdbxKey('Statement Date');

  static final KdbxKey person = KdbxKey('Person');
  static final KdbxKey documentType = KdbxKey('Document Type');
  static final KdbxKey idNumber = KdbxKey('ID Number');
  static final KdbxKey issuedDate = KdbxKey('Issued Date');
  static final KdbxKey expiryDate = KdbxKey('Expiry Date');
  static final KdbxKey nameOnDocument = KdbxKey('Name on Document');
}

enum MkItemType {
  login('login', 'Login', Icons.lock_outline),
  card('card', 'Bank Card', Icons.credit_card_outlined),
  note('note', 'Secure Note', Icons.note_outlined),
  apiKey('apikey', 'API / SSH Key', Icons.code),
  idDoc('id', 'ID / Govt Record', Icons.badge_outlined);

  const MkItemType(this.storageValue, this.label, this.icon);

  final String storageValue;
  final String label;
  final IconData icon;

  static MkItemType fromStorage(String? value) => MkItemType.values.firstWhere(
    (t) => t.storageValue == value,
    orElse: () => MkItemType.login,
  );
}

/// One field of an item type: which KDBX key it maps to, how it is labelled
/// in the UI and whether the value is stored protected (and shown masked).
class MkField {
  const MkField(
    this.key,
    this.label,
    this.icon, {
    this.protected = false,
    this.multiline = false,
  });

  final KdbxKey key;
  final String label;
  final IconData icon;
  final bool protected;
  final bool multiline;
}

@NonNls
List<MkField> mkFieldsFor(MkItemType type) => switch (type) {
  MkItemType.login => [
    MkField(KdbxKeyCommon.USER_NAME, 'Username / Email', Icons.person_outline),
    const MkField(
      KdbxKeyCommon.PASSWORD,
      'Password',
      Icons.lock_outline,
      protected: true,
    ),
    // The OTP secret itself is edited through the generic editor; the detail
    // panel renders the live code from it (see mk_vault_widgets.dart).
    MkField(MkKeys.recoveryEmail, 'Recovery Email', Icons.mail_outline),
    MkField(
      MkKeys.recoveryPhone,
      'Recovery Phone',
      Icons.phone_outlined,
      protected: true,
    ),
    MkField(
      MkKeys.recoveryCodes,
      'Recovery Codes',
      Icons.key_outlined,
      protected: true,
      multiline: true,
    ),
    const MkField(KdbxKeyCommon.URL, 'Website URL', Icons.language),
    MkField(MkKeys.notes, 'Notes', Icons.note_outlined, multiline: true),
  ],
  MkItemType.card => [
    MkField(
      MkKeys.cardNumber,
      'Card Number',
      Icons.credit_card_outlined,
      protected: true,
    ),
    MkField(MkKeys.pin, 'PIN', Icons.pin_outlined, protected: true),
    const MkField(
      KdbxKeyCommon.PASSWORD,
      'Password',
      Icons.lock_outline,
      protected: true,
    ),
    MkField(MkKeys.expiry, 'Expiry', Icons.event_outlined),
    MkField(MkKeys.cvv, 'CVV', Icons.security_outlined, protected: true),
    MkField(MkKeys.statementDate, 'Statement Date', Icons.event_note_outlined),
    MkField(KdbxKeyCommon.USER_NAME, 'Name on Card', Icons.person_outline),
    const MkField(KdbxKeyCommon.URL, 'Website URL', Icons.language),
    MkField(MkKeys.notes, 'Notes', Icons.note_outlined, multiline: true),
  ],
  MkItemType.note => [
    MkField(MkKeys.notes, 'Notes', Icons.note_outlined, multiline: true),
  ],
  MkItemType.apiKey => [
    MkField(KdbxKeyCommon.USER_NAME, 'Key ID / Username', Icons.person_outline),
    const MkField(
      KdbxKeyCommon.PASSWORD,
      'API Key / Secret',
      Icons.lock_outline,
      protected: true,
    ),
    const MkField(KdbxKeyCommon.URL, 'Host / URL', Icons.language),
    MkField(MkKeys.notes, 'Notes', Icons.note_outlined, multiline: true),
  ],
  MkItemType.idDoc => [
    MkField(MkKeys.person, 'Person', Icons.person_outline),
    MkField(MkKeys.documentType, 'Document Type', Icons.badge_outlined),
    MkField(
      MkKeys.idNumber,
      'ID Number',
      Icons.numbers,
      protected: true,
    ),
    MkField(MkKeys.issuedDate, 'Issued Date', Icons.event_outlined),
    MkField(MkKeys.expiryDate, 'Expiry Date', Icons.event_busy_outlined),
    MkField(MkKeys.nameOnDocument, 'Name on Document', Icons.person_outline),
    MkField(MkKeys.notes, 'Notes', Icons.note_outlined, multiline: true),
  ],
};

/// Document types offered for ID / Govt Record items.
@NonNls
const List<String> mkDocumentTypes = [
  'Driving Licence',
  'Aadhaar',
  'Passport',
  'PAN Card',
  'Health Card',
  'PR Card',
  'Voter ID',
  'Other',
];

/// The item type a category implies when an item is added from inside
/// that category (Mahesh, Dec 8, 2026): the Add Item popup adapts to
/// where it was opened from — Social gets a login, a Banking category
/// gets the bank card fields, IDs & Govt Records gets the ID fields.
/// Matching is by whole words of the category name, so "Kids" does not
/// accidentally read as "IDs". Null means the category implies nothing
/// and the generic type chooser is shown.
MkItemType? mkTypeForCategoryName(String? name) {
  if (name == null) {
    return null;
  }
  final lower = name.toLowerCase();
  if (lower.contains('bank')) {
    return MkItemType.card;
  }
  final words = lower
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.isNotEmpty)
      .toSet();
  if (words.contains('social') || words.contains('ott')) {
    return MkItemType.login;
  }
  if (words.contains('govt') || words.contains('ids') || words.contains('id')) {
    return MkItemType.idDoc;
  }
  if (words.contains('api') ||
      words.contains('ssh') ||
      words.contains('key') ||
      words.contains('keys')) {
    return MkItemType.apiKey;
  }
  if (words.contains('note') || words.contains('notes')) {
    return MkItemType.note;
  }
  return null;
}

/// A 0–100 security score for one entry, shown as the ring of the
/// detail panel (the second Gemini reference pairs it with the 2FA
/// card: "94% · Strong Security"). The recipe is deliberately simple
/// and fully on-device: a strong password carries most of the weight,
/// a live 2FA secret most of the rest, and recovery details the last
/// few points.
int mkSecurityScore(KdbxEntry entry) {
  var score = 0;
  final password = mkGet(entry, KdbxKeyCommon.PASSWORD);
  if (password.isNotEmpty) {
    score += mkPasswordIsStrong(password)
        ? 60
        : mkPasswordIsWeak(password)
        ? 15
        : 40;
  }
  if (mkOtpSecret(entry).isNotEmpty) {
    score += 30;
  }
  if (mkGet(entry, MkKeys.recoveryEmail).isNotEmpty ||
      mkGet(entry, MkKeys.recoveryPhone).isNotEmpty) {
    score += 5;
  }
  if (mkGet(entry, MkKeys.recoveryCodes).isNotEmpty) {
    score += 5;
  }
  return score.clamp(0, 100);
}

/// The one word verdict of [mkSecurityScore]: Strong, Fair or Weak.
String mkSecurityLabel(int score) => score >= 75
    ? 'Strong'
    : score >= 45
    ? 'Fair'
    : 'Weak';

String mkGet(KdbxEntry entry, KdbxKey key) =>
    entry.getString(key)?.getText() ?? '';

/// Writes [value] into the entry for [field]; empty values remove the field.
void mkSet(KdbxEntry entry, MkField field, String value) {
  if (value.isEmpty || (!field.protected && value.trim().isEmpty)) {
    entry.removeString(field.key);
    return;
  }
  entry.setString(
    field.key,
    field.protected ? ProtectedValue.fromString(value) : PlainValue(value),
  );
}

MkItemType mkTypeOf(KdbxEntry entry) =>
    MkItemType.fromStorage(mkGet(entry, MkKeys.type));

void mkSetType(KdbxEntry entry, MkItemType type) {
  if (type == MkItemType.login) {
    entry.removeString(MkKeys.type);
  } else {
    entry.setString(MkKeys.type, PlainValue(type.storageValue));
  }
}

bool mkIsFavorite(KdbxEntry entry) =>
    mkGet(entry, MkKeys.favorite).toLowerCase() == 'true';

void mkSetFavorite(KdbxEntry entry, bool favorite) {
  if (favorite) {
    entry.setString(MkKeys.favorite, PlainValue('true'));
  } else {
    entry.removeString(MkKeys.favorite);
  }
}

/// The OTP secret of an entry, whichever of the two field spellings holds it.
/// AuthPass writes new TOTP secrets into the `otp` field and also understands
/// the classic `OTPAuth` field (KeePassXC style otpauth:// urls).
String mkOtpSecret(KdbxEntry entry) {
  final value = mkGet(entry, MkKeys.otp);
  if (value.isNotEmpty) {
    return value;
  }
  return mkGet(entry, MkKeys.otpAuth);
}

/// The category of an entry: the name of the top level group it lives in,
/// or "General" for entries sitting directly in the root group.
String mkCategoryOf(KdbxEntry entry) {
  final breadcrumbs = entry.parent?.breadcrumbs;
  if (breadcrumbs == null || breadcrumbs.length < 2) {
    return 'General';
  }
  return breadcrumbs[1].name.get() ?? 'General';
}

bool mkIsTrashed(KdbxEntry entry) {
  final bin = entry.file.recycleBin;
  if (bin == null) {
    return false;
  }
  KdbxGroup? group = entry.parent;
  while (group != null) {
    if (group == bin) {
      return true;
    }
    group = group.parent;
  }
  return false;
}

/// Parses the date spellings MK Vault accepts in expiry style fields:
/// `2028-06-30`, `30/06/2028`, `06/2028`, `06/28`, `30 Jun 2028`, `Jun 2028`.
/// Month-only values resolve to the last day of that month.
DateTime? mkParseExpiry(String raw) {
  final value = raw.trim();
  if (value.isEmpty) {
    return null;
  }
  final iso = DateTime.tryParse(value);
  if (iso != null) {
    return iso;
  }
  var match = RegExp(
    r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})$',
  ).firstMatch(value);
  if (match != null) {
    var year = int.parse(match.group(3)!);
    if (year < 100) {
      year += 2000;
    }
    final day = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }
    return DateTime(year, month, day);
  }
  match = RegExp(r'^(\d{1,2})[/\-.](\d{2,4})$').firstMatch(value);
  if (match != null) {
    var year = int.parse(match.group(2)!);
    if (year < 100) {
      year += 2000;
    }
    final month = int.parse(match.group(1)!);
    if (month < 1 || month > 12) {
      return null;
    }
    // valid through the end of the expiry month
    return DateTime(year, month + 1, 0);
  }
  const months = {
    'jan': 1,
    'feb': 2,
    'mar': 3,
    'apr': 4,
    'may': 5,
    'jun': 6,
    'jul': 7,
    'aug': 8,
    'sep': 9,
    'oct': 10,
    'nov': 11,
    'dec': 12,
  };
  match = RegExp(
    r'^(?:(\d{1,2})\s+)?([a-zA-Z]{3,9})\.?\s+(\d{4})$',
  ).firstMatch(value);
  if (match != null) {
    final month = months[match.group(2)!.substring(0, 3).toLowerCase()];
    if (month == null) {
      return null;
    }
    final year = int.parse(match.group(3)!);
    final day = match.group(1) != null ? int.parse(match.group(1)!) : null;
    return day != null
        ? DateTime(year, month, day)
        : DateTime(year, month + 1, 0);
  }
  return null;
}

int mkPasswordClassCount(String password) {
  var classes = 0;
  if (RegExp(r'[a-z]').hasMatch(password)) {
    classes++;
  }
  if (RegExp(r'[A-Z]').hasMatch(password)) {
    classes++;
  }
  if (RegExp(r'[0-9]').hasMatch(password)) {
    classes++;
  }
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) {
    classes++;
  }
  return classes;
}

bool mkPasswordIsStrong(String password) =>
    password.length >= 12 && mkPasswordClassCount(password) >= 3;

bool mkPasswordIsWeak(String password) =>
    password.length < 8 || mkPasswordClassCount(password) <= 1;

/// One expiring document or card, for the expiry watch list.
class MkExpiry {
  const MkExpiry({
    required this.entry,
    required this.fieldLabel,
    required this.date,
  });

  final KdbxEntry entry;
  final String fieldLabel;
  final DateTime date;

  int get daysLeft {
    final now = DateTime.now();
    return DateTime(
      date.year,
      date.month,
      date.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
  }
}

/// All expiry dates in [entries] which are already past or fall within the
/// next [withinDays] days, soonest first.
List<MkExpiry> mkExpiryWatch(
  Iterable<KdbxEntry> entries, {
  int withinDays = 90,
}) {
  final result = <MkExpiry>[];
  for (final entry in entries) {
    final type = mkTypeOf(entry);
    final candidates = <(KdbxKey, String)>[
      if (type == MkItemType.card) (MkKeys.expiry, 'Card expiry'),
      if (type == MkItemType.idDoc) (MkKeys.expiryDate, 'Document expiry'),
      if (type != MkItemType.card && type != MkItemType.idDoc)
        (MkKeys.expiryDate, 'Expiry'),
    ];
    for (final (key, label) in candidates) {
      final date = mkParseExpiry(mkGet(entry, key));
      if (date == null) {
        continue;
      }
      final item = MkExpiry(entry: entry, fieldLabel: label, date: date);
      if (item.daysLeft <= withinDays) {
        result.add(item);
      }
    }
  }
  result.sort((a, b) => a.daysLeft.compareTo(b.daysLeft));
  return result;
}
