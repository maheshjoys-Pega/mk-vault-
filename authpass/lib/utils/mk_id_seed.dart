import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:kdbx/kdbx.dart';
import 'package:logging/logging.dart';
import 'package:string_literal_finder_annotations/string_literal_finder_annotations.dart';

final _logger = Logger('mk_id_seed');

/// One ready made government ID entry: a title and the document type to
/// stamp on the entry. Nothing else is seeded — above all the ID number
/// field stays empty. Real document numbers are never part of the build;
/// Mahesh types each number into its entry himself, in the app.
class MkIdDefault {
  const MkIdDefault({required this.title, required this.documentType});

  final String title;
  final String documentType;
}

/// The five default ID / Govt Record entries (Mahesh, Dec 8, 2026).
/// [MkIdDefault.documentType] values come from [mkDocumentTypes]; the
/// Ontario licence and the OHIP card use the generic spellings the app
/// offers, with the specific names carried by the entry titles.
@NonNls
const List<MkIdDefault> mkIdDefaults = [
  MkIdDefault(
    title: 'Ontario Driving Licence',
    documentType: 'Driving Licence',
  ),
  MkIdDefault(title: 'Health Card (OHIP)', documentType: 'Health Card'),
  MkIdDefault(title: 'Aadhaar', documentType: 'Aadhaar'),
  MkIdDefault(title: 'PAN Card', documentType: 'PAN Card'),
  MkIdDefault(title: 'Passport', documentType: 'Passport'),
];

/// Makes sure [file] has one ID / Govt Record entry per default document
/// type, created in the root group with only its title and document type
/// set. An entry counts as present when a non-trashed ID entry with the
/// same document type already exists — so an entry Mahesh has since
/// renamed or filled in is left exactly as it is, and nothing is ever
/// duplicated or overwritten. Safe to run on every vault open.
///
/// Returns true when the file was changed (the caller then saves it).
bool mkEnsureIdDefaults(KdbxFile file) {
  var changed = false;
  final root = file.body.rootGroup;
  final presentTypes = <String>{
    for (final entry in root.getAllEntries())
      if (!mkIsTrashed(entry) && mkTypeOf(entry) == MkItemType.idDoc)
        mkGet(entry, MkKeys.documentType),
  };
  for (final def in mkIdDefaults) {
    if (presentTypes.contains(def.documentType)) {
      continue;
    }
    final entry = KdbxEntry.create(file, root);
    root.addEntry(entry);
    entry.label = def.title;
    mkSetType(entry, MkItemType.idDoc);
    entry.setString(MkKeys.documentType, PlainValue(def.documentType));
    presentTypes.add(def.documentType);
    changed = true;
    _logger.fine('Seeded the ${def.title} ID entry.');
  }
  return changed;
}
