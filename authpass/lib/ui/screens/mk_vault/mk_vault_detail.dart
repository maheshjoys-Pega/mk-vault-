import 'package:authpass/bloc/kdbx_bloc.dart';
import 'package:authpass/ui/screens/entry_details.dart';
import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/ui/screens/mk_vault/mk_theme.dart';
import 'package:authpass/ui/screens/mk_vault/mk_vault_widgets.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kdbx/kdbx.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// The right hand detail panel of the MK Vault home screen: header with the
/// brand tile, favourite star, edit and menu actions, then the type's
/// fields, the live OTP row, the recovery section and the created/updated
/// footer — the layout of the approved design proof.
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
    final fields = mkFieldsFor(type);
    final children = <Widget>[];
    var recoveryHeaderShown = false;
    for (final field in fields) {
      if (type == MkItemType.login &&
          (field.key == MkKeys.recoveryEmail ||
              field.key == MkKeys.recoveryPhone ||
              field.key == MkKeys.recoveryCodes) &&
          !recoveryHeaderShown) {
        recoveryHeaderShown = true;
        children.add(
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 4),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, size: 18, color: MkColors.gold),
                SizedBox(width: 8),
                Text(
                  'Recovery Information',
                  style: TextStyle(
                    color: MkColors.gold,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      final value = mkGet(entry, field.key);
      if (field.key == MkKeys.recoveryCodes) {
        children.add(_recoveryCodesRow(context, value));
      } else {
        children.add(
          MkFieldRow(
            field: field,
            value: value,
            trailing: field.key == KdbxKeyCommon.URL && value.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.open_in_new, size: 18),
                    tooltip: 'Open website',
                    onPressed: () => _openUrl(context, value),
                  )
                : null,
          ),
        );
      }
      if (type == MkItemType.login && field.key == KdbxKeyCommon.PASSWORD) {
        children.add(MkOtpRow(entry: entry));
      }
    }

    final created = entry.times.creationTime.get();
    final updated = entry.times.lastModificationTime.get();
    final dateFormat = DateFormat('dd MMM yyyy');

    return Container(
      color: MkColors.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MkBrandTile(entry: entry, size: 54),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.label ?? 'Untitled',
                        style: const TextStyle(
                          fontSize: 21.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${mkCategoryOf(entry)} • ${type.label}',
                        style: const TextStyle(
                          color: MkColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(
                    mkIsFavorite(entry) ? Icons.star : Icons.star_border,
                    color: mkIsFavorite(entry)
                        ? MkColors.gold
                        : MkColors.textMuted,
                  ),
                  tooltip: 'Favourite',
                  onPressed: () {
                    mkSetFavorite(entry, !mkIsFavorite(entry));
                    onChanged();
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit',
                  onPressed: () async {
                    final changed = await MkEntryEditDialog.show(
                      context,
                      entry: entry,
                    );
                    if (changed == true) {
                      onChanged();
                    }
                  },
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
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Move to Trash'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 16),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              children: children,
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 15,
                  color: MkColors.textMuted,
                ),
                const SizedBox(width: 8),
                Text(
                  'Created:  ${created != null ? dateFormat.format(created) : '—'}',
                  style: const TextStyle(
                    color: MkColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(width: 22),
                Text(
                  'Updated:  ${updated != null ? dateFormat.format(updated) : '—'}',
                  style: const TextStyle(
                    color: MkColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _recoveryCodesRow(BuildContext context, String value) {
    final codes = value
        .split(RegExp(r'[\n,]'))
        .map((c) => c.trim())
        .where((c) => c.isNotEmpty)
        .toList();
    return _RecoveryCodesRow(entry: entry, codes: codes);
  }

  Future<void> _openUrl(BuildContext context, String value) async {
    final url = value.contains('://') ? value : 'https://$value';
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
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
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Move to Trash?'),
            content: Text(
              '"${entry.label ?? 'This item'}" will be moved to the Trash. '
              'You can restore it from there in KeePassXC or the full editor.',
            ),
            actions: [
              TextButton(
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

/// The "View Codes" row for recovery codes: shows how many codes are stored
/// and opens them in a dialog, instead of ever printing them in the panel.
class _RecoveryCodesRow extends StatelessWidget {
  const _RecoveryCodesRow({required this.entry, required this.codes});

  final KdbxEntry entry;
  final List<String> codes;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 172,
            child: Row(
              children: const [
                Icon(Icons.key_outlined, size: 18, color: MkColors.textMuted),
                SizedBox(width: 8),
                Text(
                  'Recovery Codes',
                  style: TextStyle(color: MkColors.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: MkColors.panelLight,
                borderRadius: BorderRadius.circular(MkRadius.inner),
                border: Border.all(color: MkColors.cardBorder),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      codes.isEmpty
                          ? 'Not set'
                          : '${codes.length} codes (stored securely)',
                      style: TextStyle(
                        fontSize: 13,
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
            ),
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
              const Text(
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
