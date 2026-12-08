import 'dart:typed_data';

import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:collection/collection.dart';
import 'package:kdbx/kdbx.dart';
import 'package:logging/logging.dart';
import 'package:string_literal_finder_annotations/string_literal_finder_annotations.dart';

final _logger = Logger('mk_social_seed');

/// One default entry of the Social category. [username] is the login ID
/// Mahesh uses for the service (an email or a handle); an empty username
/// means no ID could be confirmed from his documents, so the field is
/// seeded blank for him to fill in. Passwords are never seeded.
class MkSocialDefault {
  const MkSocialDefault({
    required this.title,
    required this.username,
    required this.url,
    required this.iconAsset,
  });

  final String title;
  final String username;
  final String url;
  final String iconAsset;
}

@NonNls
const String mkSocialGroupName = 'Social';

/// The four default Social entries (Mahesh, Dec 8, 2026). The Instagram
/// handle comes from his Drive documents (tagged in his wife's posts in
/// the relationship proof file); the Gmail address is his personal
/// account; the Facebook username was verified from his own connected
/// Facebook account. No X login ID appears anywhere, so X is seeded
/// without a username.
@NonNls
const List<MkSocialDefault> mkSocialDefaults = [
  MkSocialDefault(
    title: 'Facebook',
    username: 'maheshjoyss',
    url: 'https://www.facebook.com/maheshjoyss',
    iconAsset: 'assets/mk_vault_icons/facebook.png',
  ),
  MkSocialDefault(
    title: 'Instagram',
    username: 'maheshhhh_karanam',
    url: 'https://www.instagram.com/maheshhhh_karanam',
    iconAsset: 'assets/mk_vault_icons/instagram.png',
  ),
  MkSocialDefault(
    title: 'X',
    username: '',
    url: 'https://x.com',
    iconAsset: 'assets/mk_vault_icons/x.png',
  ),
  MkSocialDefault(
    title: 'Gmail',
    username: 'maheshjoys@gmail.com',
    url: 'https://mail.google.com',
    iconAsset: 'assets/mk_vault_icons/gmail.png',
  ),
];

/// Makes sure [file] has the Social category with the four default
/// entries, each carrying its brand icon. Applies to brand new vaults
/// and to existing ones alike: a missing category is created, a missing
/// entry is added, and an existing entry only gets its still empty
/// username / URL / icon filled in. Nothing is ever duplicated or
/// overwritten, so running this on every vault open is safe.
///
/// [iconPngByAsset] maps each entry's icon asset path to its PNG bytes;
/// entries whose icon bytes are missing are seeded without an icon.
/// Returns true when the file was changed (the caller then saves it).
bool mkEnsureSocialDefaults(
  KdbxFile file, {
  Map<String, Uint8List> iconPngByAsset = const {},
}) {
  var changed = false;
  final root = file.body.rootGroup;
  var group = root.groups.firstWhereOrNull(
    (g) =>
        g != file.recycleBin &&
        (g.name.get() ?? '').toLowerCase() == mkSocialGroupName.toLowerCase(),
  );
  if (group == null) {
    group = file.createGroup(parent: root, name: mkSocialGroupName);
    changed = true;
    _logger.fine('Created the Social category.');
  }
  for (final def in mkSocialDefaults) {
    final existing = group.getAllEntries().firstWhereOrNull(
      (e) =>
          !mkIsTrashed(e) &&
          (e.label ?? '').toLowerCase() == def.title.toLowerCase(),
    );
    final iconBytes = iconPngByAsset[def.iconAsset];
    if (existing == null) {
      final entry = KdbxEntry.create(file, group);
      group.addEntry(entry);
      entry.label = def.title;
      if (def.username.isNotEmpty) {
        entry.setString(KdbxKeyCommon.USER_NAME, PlainValue(def.username));
      }
      entry.setString(KdbxKeyCommon.URL, PlainValue(def.url));
      _applyIcon(file, entry, iconBytes);
      changed = true;
      _logger.fine('Seeded the ${def.title} entry in Social.');
    } else {
      if (def.username.isNotEmpty &&
          mkGet(existing, KdbxKeyCommon.USER_NAME).isEmpty) {
        existing.setString(KdbxKeyCommon.USER_NAME, PlainValue(def.username));
        changed = true;
      }
      if (mkGet(existing, KdbxKeyCommon.URL).isEmpty) {
        existing.setString(KdbxKeyCommon.URL, PlainValue(def.url));
        changed = true;
      }
      if (existing.customIcon == null &&
          _applyIcon(file, existing, iconBytes)) {
        changed = true;
      }
    }
  }
  return changed;
}

/// Gives [entry] the brand icon with the given PNG [bytes], reusing an
/// identical icon already stored in the file when there is one. Returns
/// true when an icon was applied.
bool _applyIcon(KdbxFile file, KdbxEntry entry, Uint8List? bytes) {
  if (bytes == null) {
    return false;
  }
  const equality = ListEquality<int>();
  for (final icon in file.body.meta.customIcons.values) {
    if (equality.equals(icon.data, bytes)) {
      entry.customIcon = icon;
      return true;
    }
  }
  final icon = KdbxCustomIcon(uuid: KdbxUuid.random(), data: bytes);
  file.body.meta.addCustomIcon(icon);
  entry.customIcon = icon;
  return true;
}
