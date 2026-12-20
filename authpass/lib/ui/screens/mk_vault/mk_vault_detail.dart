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

/// The main field rows of one entry, shared by the single item panel
/// and by every account section of the service panel: the type's
/// fields in order, minus the recovery trio (they live in their own
/// section — see [mkEntryRecoveryWidgets]). After the password comes
/// the strength line of the second Gemini reference: the verdict in
/// its colour and the last updated date. The live 2FA code is not a
/// row any more; it sits in the security zone's 2FA card
/// (see MkSecurityZone).
List<Widget> mkEntryMainFieldWidgets(
  BuildContext context,
  KdbxEntry entry,
  VoidCallback onChanged,
) {
  final type = mkTypeOf(entry);
  final children = <Widget>[];
  for (final field in mkFieldsFor(type)) {
    if (_isRecoveryKey(field.key)) {
      continue;
    }
    final value = mkGet(entry, field.key);
    children.add(
      MkFieldRow(
        field: field,
        value: value,
        trailing: field.key == KdbxKeyCommon.URL && value.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.open_in_new, size: 17),
                tooltip: 'Open website',
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                onPressed: () => mkOpenUrl(context, value),
              )
            : null,
      ),
    );
    if (field.key == KdbxKeyCommon.PASSWORD) {
      final line = _passwordStrengthLine(entry);
      if (line != null) {
        children.add(line);
      }
    }
  }
  return children;
}

/// The strength line under a password row: a check or warning glyph,
/// the verdict in its colour, and the last updated date.
Widget? _passwordStrengthLine(KdbxEntry entry) {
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
  final updated = entry.times.lastModificationTime.get();
  return Container(
    padding: const EdgeInsets.fromLTRB(8, 1, 4, 9),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: MkColors.borderSubtle)),
    ),
    child: Row(
      children: [
        Icon(
          strong ? Icons.check_circle_outline : Icons.warning_amber_outlined,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 6),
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
/// Recovery & Vault Details section. An empty email or phone offers
/// the second Gemini reference's "+ Add", which opens the edit form.
List<Widget> mkEntryRecoveryWidgets(
  BuildContext context,
  KdbxEntry entry,
  VoidCallback onChanged,
) {
  final children = <Widget>[];
  for (final field in mkFieldsFor(mkTypeOf(entry))) {
    if (!_isRecoveryKey(field.key)) {
      continue;
    }
    final value = mkGet(entry, field.key);
    if (field.key == MkKeys.recoveryCodes) {
      children.add(_RecoveryCodesRow(entry: entry, codes: _splitCodes(value)));
    } else {
      children.add(
        MkFieldRow(
          field: field,
          value: value,
          trailing: value.isEmpty
              ? TextButton(
                  onPressed: () => mkEditEntry(context, entry, onChanged),
                  child: const Text('+ Add'),
                )
              : null,
        ),
      );
    }
  }
  return children;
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

/// The card shell of the detail body: one rounded panel card with a
/// hairline edge, holding a group of field rows.
Widget _fieldsCard(List<Widget> rows) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    decoration: BoxDecoration(
      color: MkColors.card,
      borderRadius: BorderRadius.circular(MkRadius.container),
      border: Border.all(color: MkColors.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    ),
  );
}

/// The collapsible Recovery & Vault Details card of the single item
/// panel (first Gemini reference): a chevron header over the recovery
/// rows, expanded by default.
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
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: MkMotion.fast,
                    curve: MkMotion.standard,
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      size: 19,
                      color: MkColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Recovery & Vault Details',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: MkMotion.fast,
            curve: MkMotion.standard,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: mkEntryRecoveryWidgets(
                        context,
                        widget.entry,
                        widget.onChanged,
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

/// The right hand detail panel for one item, in the combined layout
/// of the two Gemini references: a rich header (large brand tile,
/// title, username, category and type chips, the Security Health
/// chip), the security zone (score ring + 2FA card), the fields in
/// panel cards, the collapsible Recovery & Vault Details card, and a
/// footer with the created / updated line and the edit and delete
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
                MkBrandTile(entry: entry, size: 60),
                const SizedBox(width: 14),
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
                      const SizedBox(height: 8),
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
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
              children: [
                if (hasZone) ...[
                  MkSecurityZone(entry: entry),
                  const SizedBox(height: 16),
                ],
                _fieldsCard(mkEntryMainFieldWidgets(context, entry, onChanged)),
                if (type == MkItemType.login) ...[
                  const SizedBox(height: 16),
                  MkRecoveryCard(entry: entry, onChanged: onChanged),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: MkColors.textMuted,
                ),
                const SizedBox(width: 8),
                Text(
                  'Created: ${created != null ? dateFormat.format(created) : '—'}'
                  '  •  Updated: ${updated != null ? dateFormat.format(updated) : '—'}',
                  style: TextStyle(
                    color: MkColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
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
                          const SizedBox(height: 8),
                        ],
                        ...mkEntryMainFieldWidgets(
                          context,
                          account,
                          widget.onChanged,
                        ),
                        if (mkTypeOf(account) == MkItemType.login) ...[
                          const MkSectionHeader(
                            icon: Icons.shield_outlined,
                            title: 'Recovery Information',
                          ),
                          ...mkEntryRecoveryWidgets(
                            context,
                            account,
                            widget.onChanged,
                          ),
                        ],
                        const SizedBox(height: 8),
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

/// The "View Codes" row for recovery codes: shows how many codes are stored
/// and opens them in a dialog, instead of ever printing them in the panel.
class _RecoveryCodesRow extends StatelessWidget {
  const _RecoveryCodesRow({required this.entry, required this.codes});

  final KdbxEntry entry;
  final List<String> codes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 4, 9),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: MkColors.borderSubtle)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.key_outlined, size: 15, color: MkColors.textMuted),
              SizedBox(width: 6),
              Text(
                'Recovery Codes',
                style: TextStyle(
                  color: MkColors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  codes.isEmpty
                      ? 'Not set'
                      : '${codes.length} codes (stored securely)',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: codes.isEmpty
                        ? MkColors.textMuted
                        : MkColors.textPrimary,
                  ),
                ),
              ),
              if (codes.isNotEmpty)
                TextButton(
                  onPressed: () => _showCodes(context),
                  child: const Text('View Codes'),
                ),
            ],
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

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return AlertDialog(
      title: Text('${_type.label} — ${entry.label ?? 'New item'}'),
      content: SizedBox(
        width: 490,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title'),
                autofocus: true,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<KdbxGroup>(
                initialValue: _group,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  for (final group in _allGroups)
                    DropdownMenuItem(
                      value: group,
                      child: Text(_groupLabel(group)),
                    ),
                ],
                onChanged: (group) => setState(() => _group = group),
              ),
              const SizedBox(height: 8),
              for (final field in _controllers.keys)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _fieldEditor(field, _controllers[field]!),
                ),
              if (_type == MkItemType.login)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _fieldEditor(
                    MkField(
                      MkKeys.otp,
                      'OTP / 2FA Secret',
                      Icons.apps,
                      protected: true,
                    ),
                    _otpController,
                  ),
                ),
              const SizedBox(height: 8),
              Text(
                'Tip: the full editor (detail panel menu) can also edit '
                'attachments, icons and every other field.',
                style: TextStyle(color: MkColors.textMuted, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }

  Widget _fieldEditor(MkField field, TextEditingController controller) {
    if (field.key == MkKeys.documentType) {
      final current = controller.text;
      return DropdownButtonFormField<String>(
        initialValue: mkDocumentTypes.contains(current) ? current : null,
        decoration: InputDecoration(
          labelText: field.label,
          prefixIcon: Icon(field.icon),
        ),
        items: [
          for (final type in mkDocumentTypes)
            DropdownMenuItem(value: type, child: Text(type)),
        ],
        onChanged: (value) => controller.text = value ?? '',
      );
    }
    return _ProtectedTextField(field: field, controller: controller);
  }
}

class _ProtectedTextField extends StatefulWidget {
  const _ProtectedTextField({required this.field, required this.controller});

  final MkField field;
  final TextEditingController controller;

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
      decoration: InputDecoration(
        labelText: field.label,
        prefixIcon: Icon(field.icon),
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
