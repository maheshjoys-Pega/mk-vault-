import 'package:authpass/bloc/kdbx_bloc.dart';
import 'package:authpass/ui/screens/entry_details.dart';
import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/ui/screens/mk_vault/mk_theme.dart';
import 'package:authpass/ui/screens/mk_vault/mk_vault_widgets.dart';
import 'package:authpass/utils/mk_service_groups.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kdbx/kdbx.dart';
import 'package:provider/provider.dart';

/// A small section header of the detail panel: a gold glyph and an
/// uppercase, letter-spaced label. One label language everywhere —
/// detail sections, the sidebar, the Security Center — following the
/// section headers of 1Password 8 and Proton Pass, in MK gold.
class MkSectionHeader extends StatelessWidget {
  const MkSectionHeader({super.key, required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 2),
      child: Row(
        children: [
          Icon(icon, size: 14, color: MkColors.gold),
          const SizedBox(width: 6),
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: MkColors.gold,
              fontWeight: FontWeight.w700,
              fontSize: 10.5,
              letterSpacing: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

/// A small pill in a detail header: category, item type, account count.
/// Colour stays functional punctuation (Dashlane's rule) — the pills
/// are panel tone with a hairline edge, never a second accent.
class MkDetailChip extends StatelessWidget {
  const MkDetailChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: MkColors.panelLight,
        borderRadius: BorderRadius.circular(MkRadius.full),
        border: Border.all(color: MkColors.borderSubtle),
      ),
      child: Text(
        label,
        style: TextStyle(color: MkColors.textMuted, fontSize: 11),
      ),
    );
  }
}

bool _isRecoveryKey(KdbxKey key) =>
    key == MkKeys.recoveryEmail ||
    key == MkKeys.recoveryPhone ||
    key == MkKeys.recoveryCodes;

/// Inserts the hairline between the rows of a group card, indented
/// to the value column (card edge + row padding + icon tile + gap),
/// so the eye reads one column of values down the card.
List<Widget> _divided(List<Widget> rows) => [
  for (var i = 0; i < rows.length; i++) ...[
    if (i > 0) const Divider(height: 1, indent: 66, endIndent: 20),
    rows[i],
  ],
];

/// Stacks group cards with the section gap between them (the
/// service panel's account sections hold several cards in one zone).
List<Widget> _spacedCards(List<Widget> cards) => [
  for (var i = 0; i < cards.length; i++) ...[
    if (i > 0) const SizedBox(height: 14),
    cards[i],
  ],
];

/// One group card of the detail form (1.1.8): a small gold section
/// header inside a rounded panel card, then the group's rows with
/// hairlines between them. Credentials, Details and Recovery all
/// share this shell, so the form reads as a few calm groups instead
/// of one long settings list.
class _MkGroupCard extends StatelessWidget {
  const _MkGroupCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: MkColors.card,
        borderRadius: BorderRadius.circular(MkRadius.container),
        border: Border.all(color: MkColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 2),
            child: Row(
              children: [
                Icon(icon, size: 14, color: MkColors.gold),
                const SizedBox(width: 7),
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: MkColors.gold,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                    letterSpacing: 1.3,
                  ),
                ),
              ],
            ),
          ),
          ..._divided(children),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// The grouped field cards of one entry, shared by the single item
/// panel and by every account section of the service panel. A login
/// splits into Credentials (username, password and its strength
/// meter) and Details (website, notes); the other types keep their
/// fields in one main card with the notes in a card of their own.
/// The recovery trio never appears here; it lives in the Recovery
/// card (see [MkRecoveryCard]). Empty fields arrive as quiet add
/// rows that open the edit form, so no card is a wall of "Not set".
List<Widget> mkEntryFieldCards(
  BuildContext context,
  KdbxEntry entry,
  VoidCallback onChanged,
) {
  final type = mkTypeOf(entry);
  final all = mkFieldsFor(
    type,
  ).where((field) => !_isRecoveryKey(field.key)).toList();
  final notes = all.where((field) => field.key == MkKeys.notes).toList();
  final rest = all.where((field) => field.key != MkKeys.notes).toList();

  Widget rowFor(MkField field) {
    final value = mkGet(entry, field.key);
    final row = MkFieldRow(
      field: field,
      value: value,
      onAdd: () => mkEditEntry(context, entry, onChanged),
      trailing: field.key == KdbxKeyCommon.URL && value.isNotEmpty
          ? IconButton(
              icon: const Icon(Icons.open_in_new, size: 17),
              tooltip: 'Open website',
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              onPressed: () => mkOpenUrl(context, value),
            )
          : null,
    );
    if (field.key == KdbxKeyCommon.PASSWORD) {
      final meter = _passwordStrengthMeter(entry);
      if (meter != null) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [row, meter],
        );
      }
    }
    return row;
  }

  List<Widget> rowsOf(List<MkField> group) => [for (final f in group) rowFor(f)];

  if (type == MkItemType.login) {
    final credentials = rest
        .where(
          (field) =>
              field.key == KdbxKeyCommon.USER_NAME ||
              field.key == KdbxKeyCommon.PASSWORD,
        )
        .toList();
    final details = [
      ...rest.where(
        (field) =>
            field.key != KdbxKeyCommon.USER_NAME &&
            field.key != KdbxKeyCommon.PASSWORD,
      ),
      ...notes,
    ];
    return [
      _MkGroupCard(
        icon: Icons.lock_outline,
        title: 'Credentials',
        children: rowsOf(credentials),
      ),
      if (details.isNotEmpty)
        _MkGroupCard(
          icon: Icons.language,
          title: 'Details',
          children: rowsOf(details),
        ),
    ];
  }

  final mainTitle = switch (type) {
    MkItemType.card => 'Card Details',
    MkItemType.idDoc => 'Document Details',
    MkItemType.apiKey => 'Key Details',
    MkItemType.note => 'Notes',
    MkItemType.login => 'Details',
  };
  final mainFields = type == MkItemType.note ? notes : rest;
  return [
    _MkGroupCard(
      icon: type.icon,
      title: mainTitle,
      children: rowsOf(mainFields),
    ),
    if (type != MkItemType.note && notes.isNotEmpty)
      _MkGroupCard(
        icon: Icons.note_outlined,
        title: 'Notes',
        children: rowsOf(notes),
      ),
  ];
}

/// The strength meter under a password row: three segments that
/// fill with the verdict colour, the verdict word, and the last
/// updated date. Part of the password block, so no hairline ever
/// separates it from the password it describes.
Widget? _passwordStrengthMeter(KdbxEntry entry) {
  final password = mkGet(entry, KdbxKeyCommon.PASSWORD);
  if (password.isEmpty) {
    return null;
  }
  final strong = mkPasswordIsStrong(password);
  final weak = mkPasswordIsWeak(password);
  final label = strong
      ? 'Strong'
      : weak
      ? 'Weak'
      : 'Fair';
  final color = strong
      ? MkColors.success
      : weak
      ? MkColors.danger
      : MkColors.gold;
  final filled = strong ? 3 : (weak ? 1 : 2);
  final updated = entry.times.lastModificationTime.get();
  return Padding(
    padding: const EdgeInsets.fromLTRB(66, 0, 20, 12),
    child: Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Container(
            width: 26,
            height: 4,
            decoration: BoxDecoration(
              color: i < filled ? color : MkColors.cardBorder,
              borderRadius: BorderRadius.circular(MkRadius.full),
            ),
          ),
        ],
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (updated != null)
          Text(
            '  •  Last updated ${DateFormat('dd MMM yyyy').format(updated)}',
            style: TextStyle(color: MkColors.textMuted, fontSize: 11.5),
          ),
      ],
    ),
  );
}

/// The recovery rows of a login (email, phone, codes) for the
/// Recovery card. Empty fields are add rows that open the edit
/// form, like everywhere else in the 1.1.8 form.
List<Widget> _recoveryRows(
  BuildContext context,
  KdbxEntry entry,
  VoidCallback onChanged,
) {
  final rows = <Widget>[];
  for (final field in mkFieldsFor(mkTypeOf(entry))) {
    if (!_isRecoveryKey(field.key)) {
      continue;
    }
    final value = mkGet(entry, field.key);
    if (field.key == MkKeys.recoveryCodes) {
      rows.add(
        _RecoveryCodesRow(
          entry: entry,
          codes: _splitCodes(value),
          onAdd: () => mkEditEntry(context, entry, onChanged),
        ),
      );
    } else {
      rows.add(
        MkFieldRow(
          field: field,
          value: value,
          onAdd: () => mkEditEntry(context, entry, onChanged),
        ),
      );
    }
  }
  return rows;
}

List<String> _splitCodes(String value) => value
    .split(RegExp(r'[\n,]'))
    .map((c) => c.trim())
    .where((c) => c.isNotEmpty)
    .toList();

/// Opens the edit form for [entry] and calls [onChanged] after a save.
Future<void> mkEditEntry(
  BuildContext context,
  KdbxEntry entry,
  VoidCallback onChanged,
) async {
  final changed = await MkEntryEditDialog.show(context, entry: entry);
  if (changed == true) {
    onChanged();
  }
}

/// Asks first, then moves [entry] to the Trash.
Future<void> mkMoveToTrash(
  BuildContext context,
  KdbxEntry entry,
  VoidCallback onChanged,
) async {
  final confirm = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Move to Trash?'),
      content: Text(
        '"${entry.label ?? 'This item'}" will be moved to the Trash. '
        'You can restore it from there in KeePassXC or the full editor.',
      ),
      actions: [
        // Focus starts on the safe action, never on the
        // destructive one, so an absent-minded Enter is harmless.
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Move to Trash'),
        ),
      ],
    ),
  );
  if (confirm == true) {
    entry.file.deleteEntry(entry);
    onChanged();
  }
}

/// The favourite star, edit button and overflow menu of one entry —
/// the same trio in the single item header and in every account
/// section of the service panel. The single item panel hides the
/// edit button here because its footer carries one (second Gemini
/// reference), so it passes [showEdit] false.
class MkEntryActions extends StatelessWidget {
  const MkEntryActions({
    super.key,
    required this.entry,
    required this.onChanged,
    this.showEdit = true,
  });

  final KdbxEntry entry;
  final VoidCallback onChanged;
  final bool showEdit;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(
            mkIsFavorite(entry) ? Icons.star : Icons.star_border,
            color: mkIsFavorite(entry) ? MkColors.gold : MkColors.textMuted,
          ),
          tooltip: 'Favourite',
          onPressed: () {
            mkSetFavorite(entry, !mkIsFavorite(entry));
            onChanged();
          },
        ),
        if (showEdit)
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
            onPressed: () => mkEditEntry(context, entry, onChanged),
          ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          onSelected: (value) => _onMenu(context, value),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'history',
              child: Text('Password history'),
            ),
            const PopupMenuItem(
              value: 'fullEditor',
              child: Text('Open full editor'),
            ),
            const PopupMenuItem(value: 'delete', child: Text('Move to Trash')),
          ],
        ),
      ],
    );
  }

  Future<void> _onMenu(BuildContext context, String value) async {
    switch (value) {
      case 'history':
        await _showPasswordHistory(context);
      case 'fullEditor':
        await Navigator.of(
          context,
        ).push(EntryDetailsScreen.route(entry: entry));
        onChanged();
      case 'delete':
        await mkMoveToTrash(context, entry, onChanged);
    }
  }

  Future<void> _showPasswordHistory(BuildContext context) async {
    final history = entry.history.reversed.toList();
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Password history'),
        content: SizedBox(
          width: 430,
          child: history.isEmpty
              ? const Text('No older passwords are stored for this item yet.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: history.length,
                  itemBuilder: (context, index) {
                    final old = history[index];
                    final password = mkGet(old, KdbxKeyCommon.PASSWORD);
                    final when = old.times.lastModificationTime.get();
                    return ListTile(
                      title: Text(
                        password.isEmpty ? '(empty)' : '•' * 12,
                        style: const TextStyle(letterSpacing: 1),
                      ),
                      subtitle: Text(
                        when != null
                            ? DateFormat(
                                'dd MMM yyyy, HH:mm',
                              ).format(when.toLocal())
                            : '',
                      ),
                      trailing: password.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.copy_outlined, size: 18),
                              tooltip: 'Copy this password',
                              onPressed: () => MkClipboard.copy(
                                context,
                                password,
                                'Old password',
                              ),
                            ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

/// The gold tinted security chip of the detail headers (first Gemini
/// reference): a shield and "Security Health: Strong".
class _SecurityChip extends StatelessWidget {
  const _SecurityChip({required this.entry});

  final KdbxEntry entry;

  @override
  Widget build(BuildContext context) {
    final label = mkSecurityLabel(mkSecurityScore(entry));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: MkColors.selected,
        borderRadius: BorderRadius.circular(MkRadius.full),
        border: Border.all(color: MkColors.selectedBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.shield_outlined, size: 12, color: MkColors.gold),
          const SizedBox(width: 4),
          Text(
            'Security Health: $label',
            style: TextStyle(
              color: MkColors.gold,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether the security zone (score ring + 2FA card) applies to an
/// entry: it carries a password or a 2FA secret.
bool _hasSecurityZone(KdbxEntry entry) =>
    mkGet(entry, KdbxKeyCommon.PASSWORD).isNotEmpty ||
    mkOtpSecret(entry).isNotEmpty;

/// The collapsible Recovery card of the detail form: a header row
/// with the shield tile, the title and a chevron, over the recovery
/// rows. Expanded by default; the collapse runs on the motion
/// scale and honours reduced motion. One card language with the
/// Credentials and Details cards, header inside the card instead
/// of a floating label above it.
class MkRecoveryCard extends StatefulWidget {
  const MkRecoveryCard({
    super.key,
    required this.entry,
    required this.onChanged,
  });

  final KdbxEntry entry;
  final VoidCallback onChanged;

  @override
  State<MkRecoveryCard> createState() => _MkRecoveryCardState();
}

class _MkRecoveryCardState extends State<MkRecoveryCard> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final duration = MkMotion.effective(context, MkMotion.fast);
    return Container(
      decoration: BoxDecoration(
        color: MkColors.card,
        borderRadius: BorderRadius.circular(MkRadius.container),
        border: Border.all(color: MkColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(MkRadius.container),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: MkColors.panelLight,
                      borderRadius: BorderRadius.circular(MkRadius.inner),
                      border: Border.all(color: MkColors.borderSubtle),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.shield_outlined,
                      size: 17,
                      color: MkColors.gold,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Recovery Information',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: duration,
                    curve: MkMotion.standard,
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      size: 20,
                      color: MkColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: MkMotion.standard,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _divided(
                        _recoveryRows(context, widget.entry, widget.onChanged),
                      ),
                    ),
                  )
                : const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }
}

/// The right hand detail panel for one item, in the 1.1.8 form: a
/// composed header block (large brand tile, title, username,
/// category and type chips, the Security Health chip) resting on a
/// hairline, then the security zone and the grouped field cards
/// (Credentials, Details, Recovery) entering with a short stagger,
/// the created and updated line as a quiet footer under the last
/// card, and a slim bottom bar carrying only the edit and delete
/// actions.
class MkDetailPanel extends StatelessWidget {
  const MkDetailPanel({
    super.key,
    required this.entry,
    required this.onChanged,
  });

  final KdbxEntry entry;

  /// Called after the entry was edited, favourited or deleted, so the home
  /// screen can refresh (and save).
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final type = mkTypeOf(entry);
    final created = entry.times.creationTime.get();
    final updated = entry.times.lastModificationTime.get();
    final dateFormat = DateFormat('dd MMM yyyy');
    final username = mkGet(entry, KdbxKeyCommon.USER_NAME);
    final hasZone = _hasSecurityZone(entry);

    final sections = <Widget>[
      if (hasZone) MkSecurityZone(entry: entry),
      ...mkEntryFieldCards(context, entry, onChanged),
      if (type == MkItemType.login)
        MkRecoveryCard(entry: entry, onChanged: onChanged),
    ];

    return Container(
      color: MkColors.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(24, 22, 16, 18),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: MkColors.borderSubtle),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MkBrandTile(entry: entry, size: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.label ?? 'Untitled',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (username.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          username,
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                      const SizedBox(height: 9),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          MkDetailChip(label: mkCategoryOf(entry)),
                          MkDetailChip(label: type.label),
                          if (hasZone) _SecurityChip(entry: entry),
                        ],
                      ),
                    ],
                  ),
                ),
                MkEntryActions(
                  entry: entry,
                  onChanged: onChanged,
                  showEdit: false,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              children: [
                for (var i = 0; i < sections.length; i++) ...[
                  if (i > 0) const SizedBox(height: 20),
                  MkEntrance(
                    delay: Duration(milliseconds: 70 * i),
                    child: sections[i],
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 13,
                      color: MkColors.textMuted,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      'Created ${created != null ? dateFormat.format(created) : '-'}'
                      '  •  Updated ${updated != null ? dateFormat.format(updated) : '-'}',
                      style: TextStyle(
                        color: MkColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  tooltip: 'Edit',
                  onPressed: () => mkEditEntry(context, entry, onChanged),
                ),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    size: 19,
                    color: MkColors.danger,
                  ),
                  tooltip: 'Move to Trash',
                  onPressed: () => mkMoveToTrash(context, entry, onChanged),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The detail panel for a service with one or more accounts (Mahesh,
/// Dec 8, 2026): a service header, then one section per account. A
/// single account is shown fully expanded, exactly like the single
/// item panel; with several accounts the sections form an accordion —
/// one open at a time, tap a header to switch. The open account sits
/// in a subtle zone card (the Proton Pass detail pattern). At the
/// bottom, "Add one more account" starts a new entry for the same
/// service. Presentation only: the accounts stay separate KDBX
/// entries, nothing is merged or moved.
class MkServiceDetailPanel extends StatefulWidget {
  const MkServiceDetailPanel({
    super.key,
    required this.serviceName,
    required this.category,
    required this.accounts,
    required this.initialEntry,
    required this.onChanged,
    required this.onAddAccount,
  });

  final String serviceName;
  final String category;
  final List<KdbxEntry> accounts;
  final KdbxEntry initialEntry;

  /// Called after an account was edited, favourited or deleted.
  final VoidCallback onChanged;

  /// Starts the add-account flow, cloning the service, category and
  /// website of the given account entry.
  final void Function(KdbxEntry template) onAddAccount;

  @override
  State<MkServiceDetailPanel> createState() => _MkServiceDetailPanelState();
}

class _MkServiceDetailPanelState extends State<MkServiceDetailPanel> {
  KdbxEntry? _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.accounts.contains(widget.initialEntry)
        ? widget.initialEntry
        : widget.accounts.first;
  }

  @override
  Widget build(BuildContext context) {
    final accounts = widget.accounts;
    // An account may have been trashed or edited away while the panel
    // is open; fall back to the first remaining account.
    final expanded = accounts.contains(_expanded) ? _expanded : accounts.first;
    return Container(
      color: MkColors.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MkBrandTile(entry: accounts.first, size: 60),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.serviceName,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          MkDetailChip(label: widget.category),
                          MkDetailChip(
                            label: accounts.length == 1
                                ? '1 account'
                                : '${accounts.length} accounts',
                          ),
                          if (_hasSecurityZone(accounts.first))
                            _SecurityChip(entry: accounts.first),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              children: [
                for (final account in accounts)
                  _accountSection(account, account == expanded),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(16),
            child: MkDashedBox(
              background: MkColors.selected,
              borderColor: MkColors.gold,
              radius: MkRadius.element,
              onTap: () => widget.onAddAccount(expanded ?? accounts.first),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, size: 18, color: MkColors.gold),
                    const SizedBox(width: 8),
                    Text(
                      'Add one more account',
                      style: TextStyle(
                        color: MkColors.gold,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _accountSection(KdbxEntry account, bool expanded) {
    final username = mkGet(account, KdbxKeyCommon.USER_NAME);
    final suffix = mkAccountSuffix(account.label ?? '');
    final displayName =
        suffix ??
        (username.isNotEmpty ? username : (account.label ?? 'Account'));
    final created = account.times.creationTime.get();
    final updated = account.times.lastModificationTime.get();
    final dateFormat = DateFormat('dd MMM yyyy');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = expanded ? null : account),
          borderRadius: BorderRadius.circular(MkRadius.element),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (suffix != null && username.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          username,
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                MkEntryActions(entry: account, onChanged: widget.onChanged),
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0,
                  duration: MkMotion.fast,
                  curve: MkMotion.standard,
                  child: const Icon(Icons.keyboard_arrow_down, size: 20),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: MkMotion.fast,
          curve: MkMotion.standard,
          alignment: Alignment.topCenter,
          child: expanded
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
                    decoration: BoxDecoration(
                      color: MkColors.panelLight,
                      borderRadius: BorderRadius.circular(MkRadius.container),
                      border: Border.all(color: MkColors.cardBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_hasSecurityZone(account)) ...[
                          MkSecurityZone(entry: account),
                          const SizedBox(height: 14),
                        ],
                        ..._spacedCards(
                          mkEntryFieldCards(
                            context,
                            account,
                            widget.onChanged,
                          ),
                        ),
                        if (mkTypeOf(account) == MkItemType.login) ...[
                          const SizedBox(height: 14),
                          MkRecoveryCard(
                            entry: account,
                            onChanged: widget.onChanged,
                          ),
                        ],
                        const SizedBox(height: 12),
                        Text(
                          'Created:  ${created != null ? dateFormat.format(created) : '—'}'
                          '      Updated:  ${updated != null ? dateFormat.format(updated) : '—'}',
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox(width: double.infinity, height: 0),
        ),
      ],
    );
  }
}

/// The recovery codes row, in the same pattern as every other row
/// of the form: an icon tile, the label over the summary, and the
/// View Codes action. The codes themselves never print in the
/// panel; the button opens them in a dialog. Empty, the row is a
/// quiet add row like any other empty field.
class _RecoveryCodesRow extends StatelessWidget {
  const _RecoveryCodesRow({
    required this.entry,
    required this.codes,
    required this.onAdd,
  });

  final KdbxEntry entry;
  final List<String> codes;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    if (codes.isEmpty) {
      return InkWell(
        onTap: onAdd,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: MkColors.panelLight,
                  borderRadius: BorderRadius.circular(MkRadius.inner),
                  border: Border.all(color: MkColors.borderSubtle),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.key_outlined,
                  size: 17,
                  color: MkColors.textMuted,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Add Recovery Codes',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: MkColors.textMuted,
                  ),
                ),
              ),
              Icon(Icons.add, size: 19, color: MkColors.gold),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: MkColors.panelLight,
              borderRadius: BorderRadius.circular(MkRadius.inner),
              border: Border.all(color: MkColors.borderSubtle),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.key_outlined,
              size: 17,
              color: MkColors.gold,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recovery Codes',
                  style: TextStyle(
                    color: MkColors.textMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${codes.length} codes stored securely',
                  style: const TextStyle(fontSize: 14, height: 1.35),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _showCodes(context),
            child: const Text('View Codes'),
          ),
        ],
      ),
    );
  }

  Future<void> _showCodes(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Recovery Codes'),
        content: SizedBox(
          width: 360,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: codes.length,
            itemBuilder: (context, index) => ListTile(
              dense: true,
              title: Text(
                codes[index],
                style: const TextStyle(fontFamily: 'JetBrainsMono'),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.copy_outlined, size: 18),
                onPressed: () =>
                    MkClipboard.copy(context, codes[index], 'Recovery code'),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

/// The add / edit form for one item. Fields come from the type's field spec
/// (see mk_fields.dart); every extra string field already on the entry is
/// offered as well, so nothing the full editor can set is hidden here.
class MkEntryEditDialog extends StatefulWidget {
  const MkEntryEditDialog({super.key, required this.entry});

  final KdbxEntry entry;

  static Future<bool?> show(
    BuildContext context, {
    required KdbxEntry entry,
  }) => showDialog<bool>(
    context: context,
    builder: (context) => MkEntryEditDialog(entry: entry),
  );

  @override
  State<MkEntryEditDialog> createState() => _MkEntryEditDialogState();
}

class _MkEntryEditDialogState extends State<MkEntryEditDialog> {
  late final MkItemType _type;
  late final TextEditingController _title;
  late final Map<MkField, TextEditingController> _controllers;
  late final TextEditingController _otpController;
  late final String _otpInitial;
  KdbxGroup? _group;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _type = mkTypeOf(entry);
    _title = TextEditingController(text: entry.label ?? '');
    _controllers = {
      for (final field in mkFieldsFor(_type))
        field: TextEditingController(text: mkGet(entry, field.key)),
    };
    _otpInitial = mkOtpSecret(entry);
    _otpController = TextEditingController(text: _otpInitial);
    _group = entry.parent;
  }

  @override
  void dispose() {
    _title.dispose();
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _otpController.dispose();
    super.dispose();
  }

  List<KdbxGroup> get _allGroups =>
      widget.entry.file.body.rootGroup.getAllGroups();

  String _groupLabel(KdbxGroup group) =>
      group.breadcrumbs.map((g) => g.name.get() ?? '').join(' / ');

  void _save() {
    final entry = widget.entry;
    entry.label = _title.text.trim().isEmpty ? null : _title.text.trim();
    for (final field in _controllers.keys) {
      mkSet(entry, field, _controllers[field]!.text);
    }
    if (_type == MkItemType.login) {
      final otp = _otpController.text.trim();
      if (otp != _otpInitial) {
        if (otp.isEmpty) {
          entry.removeString(MkKeys.otp);
          entry.removeString(MkKeys.otpAuth);
        } else {
          entry.setString(MkKeys.otp, ProtectedValue.fromString(otp));
          entry.removeString(MkKeys.otpAuth);
        }
      }
    }
    final targetGroup = _group;
    if (targetGroup != null && targetGroup != entry.parent) {
      entry.file.move(entry, targetGroup);
    }
    Navigator.of(context).pop(true);
  }

  /// The contemporary field chrome of the edit form: a filled,
  /// subtle surface at the element radius, the strong control edge
  /// at rest, and a gold edge one step heavier on focus. Shared by
  /// text fields and dropdowns so the whole form is one system.
  InputDecoration _decoration(MkField? field, {Widget? suffixIcon}) {
    OutlineInputBorder border(Color color, {double width = 1}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(MkRadius.element),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      prefixIcon: field == null ? null : Icon(field.icon, size: 19),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: MkColors.panelLight,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border(MkColors.cardBorder),
      enabledBorder: border(MkColors.borderControl),
      focusedBorder: border(MkColors.gold, width: 1.5),
      errorBorder: border(MkColors.danger),
      focusedErrorBorder: border(MkColors.danger, width: 1.5),
      hintStyle: TextStyle(color: MkColors.textMuted),
    );
  }

  /// A form field with its label above it, the contemporary
  /// pattern: the label never floats or shrinks away, so the form
  /// scans top to bottom like the view mode cards it mirrors.
  Widget _labelled(String label, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: MkColors.textMuted,
            ),
          ),
        ),
        child,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return Dialog(
      backgroundColor: MkColors.panel,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: MkColors.panelLight,
                      borderRadius: BorderRadius.circular(MkRadius.element),
                      border: Border.all(color: MkColors.borderSubtle),
                    ),
                    alignment: Alignment.center,
                    child: Icon(_type.icon, size: 20, color: MkColors.gold),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit ${_type.label}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          entry.label ?? 'New item',
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 12,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _labelled(
                      'Title',
                      TextField(
                        controller: _title,
                        decoration: _decoration(null),
                        autofocus: true,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _labelled(
                      'Category',
                      DropdownButtonFormField<KdbxGroup>(
                        initialValue: _group,
                        decoration: _decoration(null),
                        items: [
                          for (final group in _allGroups)
                            DropdownMenuItem(
                              value: group,
                              child: Text(_groupLabel(group)),
                            ),
                        ],
                        onChanged: (group) => setState(() => _group = group),
                      ),
                    ),
                    for (final field in _controllers.keys) ...[
                      const SizedBox(height: 16),
                      _labelled(
                        field.label,
                        _fieldEditor(field, _controllers[field]!),
                      ),
                    ],
                    if (_type == MkItemType.login) ...[
                      const SizedBox(height: 16),
                      _labelled(
                        'OTP / 2FA Secret',
                        _fieldEditor(
                          MkField(
                            MkKeys.otp,
                            'OTP / 2FA Secret',
                            Icons.apps,
                            protected: true,
                          ),
                          _otpController,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      'Tip: the full editor (detail panel menu) can also '
                      'edit attachments, icons and every other field.',
                      style: TextStyle(
                        color: MkColors.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  const Spacer(),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: _save, child: const Text('Save')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldEditor(MkField field, TextEditingController controller) {
    if (field.key == MkKeys.documentType) {
      final current = controller.text;
      return DropdownButtonFormField<String>(
        initialValue: mkDocumentTypes.contains(current) ? current : null,
        decoration: _decoration(field),
        items: [
          for (final type in mkDocumentTypes)
            DropdownMenuItem(value: type, child: Text(type)),
        ],
        onChanged: (value) => controller.text = value ?? '',
      );
    }
    return _ProtectedTextField(
      field: field,
      controller: controller,
      decoration: _decoration(field),
    );
  }
}

class _ProtectedTextField extends StatefulWidget {
  const _ProtectedTextField({
    required this.field,
    required this.controller,
    required this.decoration,
  });

  final MkField field;
  final TextEditingController controller;
  final InputDecoration decoration;

  @override
  State<_ProtectedTextField> createState() => _ProtectedTextFieldState();
}

class _ProtectedTextFieldState extends State<_ProtectedTextField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    return TextField(
      controller: widget.controller,
      obscureText: field.protected && !_visible,
      maxLines: field.multiline ? 4 : 1,
      decoration: widget.decoration.copyWith(
        suffixIcon: field.protected
            ? IconButton(
                icon: Icon(
                  _visible
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() => _visible = !_visible),
              )
            : null,
      ),
    );
  }
}

/// Reads the [KdbxBloc] out of the widget tree — small helper so the detail
/// panel and dialogs do not each repeat the lookup.
extension MkBlocContext on BuildContext {
  KdbxBloc get mkKdbxBloc => read<KdbxBloc>();
}
