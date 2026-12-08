import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/utils/mk_social_seed.dart';
import 'package:kdbx/kdbx.dart';
import 'package:string_literal_finder_annotations/string_literal_finder_annotations.dart';

/// Presentation grouping of login entries into services (Mahesh,
/// Dec 8, 2026).
///
/// Several stored entries can be accounts of the same service: two
/// Gmail logins, a personal and a work Facebook, and so on. The list
/// shows such accounts as ONE service item, and the detail panel shows
/// one section per account. This is a display grouping only — the
/// stored entries are never merged, moved or renamed; the vault stays
/// a standard KDBX file.
///
/// Two login entries in the same category belong to the same service
/// when they share the base name of their title (the part before the
/// " — " separator, so "Gmail — Work" and "Gmail" are both Gmail) or
/// when their website URLs share the same host (so "Personal Mail" and
/// "Work Mail" pointing at mail.google.com are one service too).

/// The base name of an entry title: everything before the first
/// em dash separator, trimmed. A title without a separator is its own
/// base name.
@NonNls
String mkBaseName(String label) {
  final trimmed = label.trim();
  final index = trimmed.indexOf('—');
  if (index < 0) {
    return trimmed;
  }
  final base = trimmed.substring(0, index).trim();
  return base.isEmpty ? trimmed : base;
}

/// The account part of an entry title: everything after the first
/// em dash separator ("Gmail — Work" → "Work"), or null when the title
/// carries no separator.
@NonNls
String? mkAccountSuffix(String label) {
  final index = label.indexOf('—');
  if (index < 0) {
    return null;
  }
  final suffix = label.substring(index + 1).trim();
  return suffix.isEmpty ? null : suffix;
}

/// The host of a website URL, lowercased and without a leading "www.".
/// Null when the value holds no usable host.
@NonNls
String? mkUrlHost(String url) {
  var value = url.trim().toLowerCase();
  if (value.isEmpty) {
    return null;
  }
  if (!value.contains('://')) {
    value = 'https://$value';
  }
  final host = Uri.tryParse(value)?.host ?? '';
  if (host.isEmpty) {
    return null;
  }
  return host.startsWith('www.') ? host.substring(4) : host;
}

/// The service name an entry belongs to: its title's base name.
@NonNls
String mkServiceNameOf(KdbxEntry entry) => mkBaseName(entry.label ?? '');

/// Whether [name] is one of the seeded Social services (Facebook,
/// Instagram, X, Gmail) — matched case-insensitively.
@NonNls
bool mkIsKnownServiceName(String name) {
  final lower = name.trim().toLowerCase();
  return mkSocialDefaults.any((def) => def.title.toLowerCase() == lower);
}

/// Whether [entry] should be presented through the service detail
/// view even when it is (so far) the service's only account: it is a
/// login whose title names an account of a service ("Gmail — Work")
/// or matches one of the seeded Social services.
bool mkLooksLikeService(KdbxEntry entry) {
  if (mkTypeOf(entry) != MkItemType.login || mkIsTrashed(entry)) {
    return false;
  }
  final label = entry.label ?? '';
  if (label.contains('—')) {
    return true;
  }
  return mkIsKnownServiceName(mkBaseName(label));
}

/// One service: two or more login entries of the same category that
/// belong together, with the accounts in display order.
class MkServiceGroup {
  const MkServiceGroup({
    required this.name,
    required this.category,
    required this.accounts,
  });

  /// Display name of the service ("Gmail", or the shared host when the
  /// accounts carry unrelated titles).
  final String name;

  /// The category (top level group name) all accounts live in.
  final String category;

  /// The account entries, sorted by account suffix, then username.
  final List<KdbxEntry> accounts;

  KdbxEntry get primary => accounts.first;

  bool contains(KdbxEntry entry) => accounts.contains(entry);
}

/// Groups the login entries in [entries] into services. Only groups
/// with at least two accounts are returned; single logins, non-login
/// items and trashed entries never group. The grouping is computed
/// fresh from the given entries — pass the visible entries for the
/// list, or all live entries for the detail panel.
List<MkServiceGroup> mkServiceGroups(Iterable<KdbxEntry> entries) {
  final candidates = entries
      .where(
        (e) => mkTypeOf(e) == MkItemType.login && !mkIsTrashed(e),
      )
      .toList();
  if (candidates.length < 2) {
    return const [];
  }
  final bases = [for (final e in candidates) mkBaseName(e.label ?? '')];
  final hosts = [
    for (final e in candidates) mkUrlHost(mkGet(e, KdbxKeyCommon.URL)),
  ];
  final categories = [for (final e in candidates) mkCategoryOf(e)];

  // Union-find over the candidate indices: two entries join when they
  // sit in the same category and share a base name or a website host.
  final parent = [for (var i = 0; i < candidates.length; i++) i];
  int find(int i) {
    while (parent[i] != i) {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  }

  for (var i = 0; i < candidates.length; i++) {
    for (var j = i + 1; j < candidates.length; j++) {
      if (categories[i] != categories[j]) {
        continue;
      }
      final sameName =
          bases[i].isNotEmpty &&
          bases[i].toLowerCase() == bases[j].toLowerCase();
      final sameHost = hosts[i] != null && hosts[i] == hosts[j];
      if (sameName || sameHost) {
        final ri = find(i);
        final rj = find(j);
        if (ri != rj) {
          parent[rj] = ri;
        }
      }
    }
  }

  final clusters = <int, List<int>>{};
  for (var i = 0; i < candidates.length; i++) {
    clusters.putIfAbsent(find(i), () => []).add(i);
  }

  final groups = <MkServiceGroup>[];
  for (final indices in clusters.values) {
    if (indices.length < 2) {
      continue;
    }
    final accounts = [for (final i in indices) candidates[i]]
      ..sort((a, b) {
        final suffixA = mkAccountSuffix(a.label ?? '') ?? '';
        final suffixB = mkAccountSuffix(b.label ?? '') ?? '';
        final bySuffix = suffixA.toLowerCase().compareTo(suffixB.toLowerCase());
        if (bySuffix != 0) {
          return bySuffix;
        }
        final byUser = mkGet(a, KdbxKeyCommon.USER_NAME).toLowerCase().compareTo(
          mkGet(b, KdbxKeyCommon.USER_NAME).toLowerCase(),
        );
        if (byUser != 0) {
          return byUser;
        }
        return (a.label ?? '').toLowerCase().compareTo(
          (b.label ?? '').toLowerCase(),
        );
      });
    groups.add(
      MkServiceGroup(
        name: _groupName(indices, bases, hosts),
        category: categories[indices.first],
        accounts: accounts,
      ),
    );
  }
  groups.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return groups;
}

/// The display name for one cluster: the shared base name when every
/// account agrees on it, otherwise the host the accounts share,
/// otherwise the first account's base name.
String _groupName(List<int> indices, List<String> bases, List<String?> hosts) {
  final first = bases[indices.first];
  if (indices.every(
    (i) => bases[i].toLowerCase() == first.toLowerCase(),
  )) {
    return first;
  }
  final hostCounts = <String, int>{};
  for (final i in indices) {
    final host = hosts[i];
    if (host != null) {
      hostCounts[host] = (hostCounts[host] ?? 0) + 1;
    }
  }
  final shared = hostCounts.entries
      .where((e) => e.value >= 2)
      .toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  if (shared.isNotEmpty) {
    return shared.first.key;
  }
  return first;
}

/// The service group in [groups] that [entry] belongs to, if any.
MkServiceGroup? mkGroupOf(KdbxEntry entry, List<MkServiceGroup> groups) {
  for (final group in groups) {
    if (group.contains(entry)) {
      return group;
    }
  }
  return null;
}
