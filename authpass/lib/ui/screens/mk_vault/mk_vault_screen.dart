import 'dart:async';
import 'dart:io' as io;

import 'package:authpass/bloc/app_data.dart';
import 'package:authpass/bloc/kdbx_bloc.dart';
import 'package:authpass/ui/screens/about.dart';
import 'package:authpass/ui/screens/password_generator.dart';
import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/ui/screens/mk_vault/mk_theme.dart';
import 'package:authpass/ui/screens/mk_vault/mk_unlock_screen.dart';
import 'package:authpass/ui/screens/mk_vault/mk_vault_detail.dart';
import 'package:authpass/ui/screens/mk_vault/mk_vault_widgets.dart';
import 'package:authpass/ui/screens/preferences.dart';
import 'package:authpass/utils/mk_id_seed.dart';
import 'package:authpass/utils/mk_service_groups.dart';
import 'package:authpass/utils/mk_social_seed.dart';
import 'package:authpass/utils/mk_vault_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:kdbx/kdbx.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as path;
import 'package:provider/provider.dart';

final _logger = Logger('mk_vault_screen');

enum _MkView { all, favorites, recent, group, type, trash, security, backup }

/// One row of the item list: either a single entry, or a service whose
/// accounts are grouped into one item (see mk_service_groups.dart).
class _MkRow {
  const _MkRow.entry(this.entry) : group = null;
  const _MkRow.service(this.group) : entry = null;

  final KdbxEntry? entry;
  final MkServiceGroup? group;

  bool get isService => group != null;
}

/// MK Vault's home screen (Windows desktop): the three pane layout of the
/// approved design — category sidebar, item cards, detail panel — over a
/// status bar. All data comes straight from the opened KDBX files; nothing
/// here touches the vault format or the crypto code.
class MkVaultScreen extends StatefulWidget {
  const MkVaultScreen({super.key});

  @override
  State<MkVaultScreen> createState() => _MkVaultScreenState();
}

class _MkVaultScreenState extends State<MkVaultScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  StreamSubscription<KdbxFile>? _saveSubscription;
  final Set<KdbxFile> _backedUpOnOpen = {};
  final Set<KdbxFile> _socialSeeded = {};
  final Set<KdbxFile> _idSeeded = {};

  _MkView _view = _MkView.all;
  KdbxGroup? _group;
  MkItemType? _type;
  KdbxEntry? _selected;
  String? _categoryFilter;
  bool _sortByName = true;
  bool _grid = false;

  KdbxBloc get _bloc => context.read<KdbxBloc>();

  @override
  void initState() {
    super.initState();
    _saveSubscription = _bloc.fileSaved.listen((file) async {
      final source = _bloc.fileForKdbxFile(file).fileSource;
      final local = MkVaultServices.localFileFor(source);
      if (local != null) {
        await MkVaultServices.createBackup(local);
      }
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _saveSubscription?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ data

  List<KdbxFile> get _files => _bloc.openedFilesKdbx;

  List<KdbxEntry> get _allEntries => [
    for (final file in _files) ...file.body.rootGroup.getAllEntries(),
  ];

  List<KdbxEntry> get _liveEntries =>
      _allEntries.where((e) => !mkIsTrashed(e)).toList();

  /// Top level groups across all files (the sidebar categories), in the
  /// order they appear, recycle bins excluded.
  List<KdbxGroup> get _categories {
    final result = <KdbxGroup>[];
    for (final file in _files) {
      for (final group in file.body.rootGroup.groups) {
        if (group != file.recycleBin) {
          result.add(group);
        }
      }
    }
    return result;
  }

  int _countIn(KdbxGroup group) =>
      group.getAllEntries().where((e) => !mkIsTrashed(e)).length;

  List<KdbxEntry> get _visibleEntries {
    var entries = switch (_view) {
      _MkView.trash => _allEntries.where(mkIsTrashed).toList(),
      _MkView.favorites => _liveEntries.where(mkIsFavorite).toList(),
      _MkView.recent => _recentEntries(),
      _MkView.group =>
        (_group?.getAllEntries() ?? const <KdbxEntry>[])
            .where((e) => !mkIsTrashed(e))
            .toList(),
      _MkView.type => _liveEntries.where((e) => mkTypeOf(e) == _type).toList(),
      _ => _liveEntries,
    };
    if (_categoryFilter != null && _view != _MkView.group) {
      entries = entries
          .where((e) => mkCategoryOf(e) == _categoryFilter)
          .toList();
    }
    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      entries = entries.where((e) {
        final haystack = [
          e.label ?? '',
          mkGet(e, KdbxKeyCommon.USER_NAME),
          mkGet(e, KdbxKeyCommon.URL),
          mkCategoryOf(e),
        ].join(' ').toLowerCase();
        return haystack.contains(query);
      }).toList();
    }
    if (_view != _MkView.recent) {
      if (_sortByName) {
        entries.sort(
          (a, b) => (a.label ?? '').toLowerCase().compareTo(
            (b.label ?? '').toLowerCase(),
          ),
        );
      } else {
        entries.sort((a, b) {
          final at = a.times.lastModificationTime.get();
          final bt = b.times.lastModificationTime.get();
          return (bt ?? DateTime(0)).compareTo(at ?? DateTime(0));
        });
      }
    }
    return entries;
  }

  List<KdbxEntry> _recentEntries() {
    final entries = _liveEntries.toList();
    entries.sort((a, b) {
      final at = a.times.lastModificationTime.get();
      final bt = b.times.lastModificationTime.get();
      return (bt ?? DateTime(0)).compareTo(at ?? DateTime(0));
    });
    return entries.take(10).toList();
  }

  String get _viewTitle => switch (_view) {
    _MkView.all => 'All Items',
    _MkView.favorites => 'Favorites',
    _MkView.recent => 'Recent',
    _MkView.group => _group?.name.get() ?? 'Category',
    _MkView.type => _type?.label ?? 'Items',
    _MkView.trash => 'Trash',
    _MkView.security => 'Security Center',
    _MkView.backup => 'Backup & Restore',
  };

  // --------------------------------------------------------------- actions

  void _select(_MkView view, {KdbxGroup? group, MkItemType? type}) {
    setState(() {
      _view = view;
      _group = group;
      _type = type;
      _selected = null;
    });
  }

  /// Seeds the default Social category (Facebook, Instagram, X, Gmail
  /// with brand icons) into a freshly opened vault file, for new and
  /// existing vaults alike, and saves the file when anything was added.
  Future<void> _seedSocial(KdbxFile file) async {
    try {
      final icons = <String, Uint8List>{};
      for (final def in mkSocialDefaults) {
        try {
          final data = await rootBundle.load(def.iconAsset);
          icons[def.iconAsset] = data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        } catch (e, stackTrace) {
          _logger.warning(
            'Brand icon ${def.iconAsset} could not be loaded.',
            e,
            stackTrace,
          );
        }
      }
      if (mkEnsureSocialDefaults(file, iconPngByAsset: icons)) {
        await _bloc.saveFile(file);
        if (mounted) {
          setState(() {});
        }
      }
    } catch (e, stackTrace) {
      _logger.warning('Seeding the Social category failed.', e, stackTrace);
    }
  }

  /// Seeds the ready made government ID entries (driving licence, health
  /// card, Aadhaar, PAN, passport — document type set, number field left
  /// empty for Mahesh to fill in) into a freshly opened vault file, and
  /// saves the file when anything was added.
  Future<void> _seedIds(KdbxFile file) async {
    try {
      if (mkEnsureIdDefaults(file)) {
        await _bloc.saveFile(file);
        if (mounted) {
          setState(() {});
        }
      }
    } catch (e, stackTrace) {
      _logger.warning('Seeding the ID entries failed.', e, stackTrace);
    }
  }

  Future<void> _saveAll() async {
    var saved = 0;
    for (final file in _files) {
      if (file.isDirty) {
        await _bloc.saveFile(file);
        saved++;
      }
    }
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved == 0
              ? 'Nothing to save — the vault is already saved.'
              : 'Vault saved. A backup copy was kept.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
    setState(() {});
  }

  Future<void> _lock() async {
    await _bloc.closeAllFiles(clearQuickUnlock: false);
    if (!mounted) {
      return;
    }
    await Navigator.of(
      context,
      rootNavigator: true,
    ).pushAndRemoveUntil(MkUnlockScreen.route(), (_) => false);
  }

  Future<void> _addCategory() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New Category'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Category name'),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Add Category'),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || _files.isEmpty) {
      return;
    }
    final file = _files.first;
    file.createGroup(parent: file.body.rootGroup, name: name.trim());
    setState(() {});
    await _saveAll();
  }

  Future<void> _addItem() async {
    if (_files.isEmpty) {
      return;
    }
    // The Add Item popup adapts to where it was opened from (Mahesh,
    // Dec 8, 2026): inside a category it pre-selects that category and
    // the type the category implies (Social → login, Banking → bank
    // card, IDs & Govt Records → ID fields), and the edit form that
    // follows shows exactly that type's fields. From a type view it
    // takes that type. Anywhere else the generic chooser opens.
    KdbxGroup? contextGroup;
    MkItemType? contextType;
    if (_view == _MkView.group && _group != null) {
      contextGroup = _group;
      contextType = mkTypeForCategoryName(_group!.name.get());
    } else if (_view == _MkView.type && _type != null) {
      contextType = _type;
    } else if (_categoryFilter != null) {
      contextType = mkTypeForCategoryName(_categoryFilter);
      for (final group in _categories) {
        if (group.name.get() == _categoryFilter) {
          contextGroup = group;
          break;
        }
      }
    }
    final choice = await showDialog<_AddChoice>(
      context: context,
      builder: (context) => _AddItemDialog(
        lockedType: contextType,
        lockedGroup: contextGroup,
      ),
    );
    if (choice == null || !mounted) {
      return;
    }
    final file = _files.first;
    final group = choice.group ?? file.body.rootGroup;
    final entry = _bloc.createEntry(file: file, group: group);
    mkSetType(entry, choice.type);
    entry.label = choice.title;
    setState(() {
      _selected = entry;
      if (group != file.body.rootGroup) {
        _view = _MkView.group;
        _group = group;
      }
    });
    final changed = await MkEntryEditDialog.show(context, entry: entry);
    if (changed == true) {
      await _saveAll();
    } else {
      _bloc.discardUntouchedNewEntry(entry);
    }
    if (mounted) {
      setState(() {});
    }
  }

  /// "Add one more account" of the service panel: creates a login in
  /// the same category as [template], titled `<Service> — ` for
  /// Mahesh to complete, with the service's website and brand icon
  /// carried over, and opens the edit form on it.
  Future<void> _addAccount(KdbxEntry template) async {
    final file = template.file;
    final group = template.parent ?? file.body.rootGroup;
    final entry = _bloc.createEntry(file: file, group: group);
    mkSetType(entry, MkItemType.login);
    entry.label = '${mkServiceNameOf(template)} — ';
    final url = mkGet(template, KdbxKeyCommon.URL);
    if (url.isNotEmpty) {
      entry.setString(KdbxKeyCommon.URL, PlainValue(url));
    }
    if (template.customIcon != null) {
      entry.customIcon = template.customIcon;
    }
    setState(() => _selected = entry);
    final changed = await MkEntryEditDialog.show(context, entry: entry);
    if (changed == true) {
      await _saveAll();
    } else {
      _bloc.discardUntouchedNewEntry(entry);
      if (mounted) {
        setState(() => _selected = template);
      }
    }
    if (mounted) {
      setState(() {});
    }
  }

  /// The list rows for [entries]: services collapse into one row at
  /// their first account's position. The Trash never groups — a
  /// trashed account is restored or deleted on its own.
  List<_MkRow> _rowsFor(List<KdbxEntry> entries) {
    if (_view == _MkView.trash) {
      return [for (final e in entries) _MkRow.entry(e)];
    }
    final groups = mkServiceGroups(entries);
    if (groups.isEmpty) {
      return [for (final e in entries) _MkRow.entry(e)];
    }
    final grouped = {for (final g in groups) ...g.accounts};
    final emitted = <MkServiceGroup>{};
    final rows = <_MkRow>[];
    for (final e in entries) {
      if (!grouped.contains(e)) {
        rows.add(_MkRow.entry(e));
        continue;
      }
      final group = mkGroupOf(e, groups)!;
      if (emitted.add(group)) {
        rows.add(_MkRow.service(group));
      }
    }
    return rows;
  }

  // ----------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    // The Light / Dark choice lives in the app preferences (AppData),
    // never in the vault file; no stored choice means Dark.
    final appData = context.watch<AppData>();
    final light = appData.theme == AppDataTheme.light;
    return Theme(
      data: mkVaultThemeFor(light: light),
      child: Scaffold(
        body: StreamBuilder<OpenedKdbxFiles>(
          stream: _bloc.openedFilesChanged,
          initialData: _bloc.openedFiles,
          builder: (context, snapshot) {
            // One backup per file per session, taken as the vault opens,
            // so there is always a "before this session" copy.
            for (final file in _files) {
              if (_backedUpOnOpen.add(file)) {
                final source = _bloc.fileForKdbxFile(file).fileSource;
                final local = MkVaultServices.localFileFor(source);
                if (local != null) {
                  unawaited(MkVaultServices.createBackup(local));
                }
              }
              if (_socialSeeded.add(file)) {
                unawaited(_seedSocial(file));
              }
              if (_idSeeded.add(file)) {
                unawaited(_seedIds(file));
              }
            }
            return Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    HardwareKeyboard.instance.isControlPressed &&
                    (event.logicalKey == LogicalKeyboardKey.keyF ||
                        event.logicalKey == LogicalKeyboardKey.keyK)) {
                  _searchFocus.requestFocus();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: Column(
                children: [
                  _topBar(),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _sidebar(),
                        const VerticalDivider(width: 1),
                        Expanded(
                          // Switching views crossfades on the
                          // moderate band instead of snapping: the
                          // panes, Security Center and Backup read
                          // as pages of one app.
                          child: AnimatedSwitcher(
                            duration: MkMotion.effective(
                              context,
                              MkMotion.moderate,
                            ),
                            switchInCurve: MkMotion.enter,
                            switchOutCurve: MkMotion.exit,
                            child: _viewBody(),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _statusBar(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// The content right of the sidebar for the current view, keyed
  /// so the switcher in [build] can crossfade between views: the
  /// item panes (list or grid arrangement), the Security Center,
  /// or Backup & Restore. The list and grid arrangements carry
  /// different keys as well, so toggling between them crossfades
  /// instead of snapping; a selection change inside one view
  /// keeps its key and never animates here.
  Widget _viewBody() {
    if (_view == _MkView.security) {
      return KeyedSubtree(
        key: const ValueKey('mk-view-security'),
        child: _securityView(),
      );
    }
    if (_view == _MkView.backup) {
      return KeyedSubtree(
        key: const ValueKey('mk-view-backup'),
        child: _backupView(),
      );
    }
    return Row(
      key: ValueKey(_grid ? 'mk-view-grid' : 'mk-view-list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_grid) ...[
          Expanded(child: _listPane()),
          const VerticalDivider(width: 1),
          SizedBox(width: 440, child: _detailArea()),
        ] else ...[
          SizedBox(width: 438, child: _listPane()),
          const VerticalDivider(width: 1),
          Expanded(child: _detailArea()),
        ],
      ],
    );
  }

  /// The detail area with its panel swap: the outgoing panel fades
  /// out while the incoming one fades in over a small rise, on the
  /// moderate band, instead of the two snapping past each other.
  Widget _detailArea() {
    return AnimatedSwitcher(
      duration: MkMotion.effective(context, MkMotion.moderate),
      switchInCurve: MkMotion.enter,
      switchOutCurve: MkMotion.exit,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.02),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: _detailPanel(),
    );
  }

  /// The detail panel itself: the service panel when the selection
  /// belongs to a service (grouped accounts, or a lone account of a
  /// known service), the single item panel otherwise. Every branch
  /// carries a key, which the switcher above needs to tell the
  /// panels apart.
  Widget _detailPanel() {
    final selected = _selected;
    if (selected == null) {
      return KeyedSubtree(
        key: const ValueKey('mk-detail-empty'),
        child: _emptyDetail(),
      );
    }
    Future<void> onChanged() async {
      if (_selected != null &&
          mkIsTrashed(_selected!) &&
          _view != _MkView.trash) {
        _selected = null;
      }
      setState(() {});
      await _saveAll();
    }

    if (!mkIsTrashed(selected)) {
      final groups = mkServiceGroups(_liveEntries);
      final group = mkGroupOf(selected, groups);
      if (group != null || mkLooksLikeService(selected)) {
        final accounts = group?.accounts ?? [selected];
        return MkServiceDetailPanel(
          key: ValueKey(
            'mk-service-${group?.category ?? mkCategoryOf(selected)}'
            '-${group?.name ?? mkServiceNameOf(selected)}'
            '-${accounts.length}',
          ),
          serviceName: group?.name ?? mkServiceNameOf(selected),
          category: group?.category ?? mkCategoryOf(selected),
          accounts: accounts,
          initialEntry: selected,
          onChanged: onChanged,
          onAddAccount: _addAccount,
        );
      }
    }
    return MkDetailPanel(
      key: ValueKey(selected.uuid.toString()),
      entry: selected,
      onChanged: onChanged,
    );
  }

  // --------------------------------------------------------------- top bar

  /// The slim top bar across the whole window (Mahesh, Dec 8, 2026,
  /// and the composition of the second Gemini reference): the current
  /// view and its count on the left, the search centred and wide in
  /// the middle, and on the right the Password Generator and the
  /// auto-lock pill. The list pane's own toolbar keeps only the
  /// category dropdown and Add Item.
  Widget _topBar() {
    final count = _rowsFor(_visibleEntries).length;
    return Container(
      height: 56,
      decoration: BoxDecoration(
        color: MkColors.panel,
        border: Border(bottom: BorderSide(color: MkColors.borderSubtle)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _viewTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  count == 1 ? '1 item' : '$count items',
                  style: TextStyle(
                    color: MkColors.textMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocus,
                  decoration: InputDecoration(
                    hintText: 'Search vault',
                    prefixIcon: const Icon(Icons.search, size: 19),
                    suffixIcon: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: MkColors.panelLight,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: MkColors.cardBorder),
                        ),
                        child: Text(
                          'Ctrl K',
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    suffixIconConstraints: const BoxConstraints(
                      minWidth: 0,
                      minHeight: 0,
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: _openPasswordGenerator,
                  icon: const Icon(Icons.password, size: 18),
                  label: const Text('Password Generator'),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: MkColors.panelLight,
                    borderRadius: BorderRadius.circular(MkRadius.full),
                    border: Border.all(color: MkColors.cardBorder),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 14,
                        color: MkColors.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Auto-lock: 5 min',
                        style: TextStyle(
                          color: MkColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openPasswordGenerator() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Theme(
          data: mkVaultThemeFor(light: MkColors.isLight),
          child: const PasswordGeneratorScreen(
            finishButton: FinishButtonStyle.done,
          ),
        ),
      ),
    );
  }

  /// Stores the Light / Dark choice in the app preferences (AppData).
  /// The vault file is never touched for this.
  void _setTheme(bool light) {
    context.read<AppDataBloc>().update(
      (builder, data) =>
          builder.theme = light ? AppDataTheme.light : AppDataTheme.dark,
    );
  }

  /// The Light / Dark segmented toggle pinned in the sidebar, above
  /// the Actions button — the visible theme switch Mahesh asked for.
  Widget _themeToggle() {
    final light = MkColors.isLight;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: MkColors.panelLight,
        borderRadius: BorderRadius.circular(MkRadius.element),
        border: Border.all(color: MkColors.cardBorder),
      ),
      child: Row(
        children: [
          _themeSegment(
            icon: Icons.dark_mode_outlined,
            label: 'Dark',
            selected: !light,
            onTap: () => _setTheme(false),
          ),
          _themeSegment(
            icon: Icons.light_mode_outlined,
            label: 'Light',
            selected: light,
            onTap: () => _setTheme(true),
          ),
        ],
      ),
    );
  }

  Widget _themeSegment({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(MkRadius.inner),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MkRadius.inner),
          child: AnimatedContainer(
            duration: MkMotion.fast,
            curve: MkMotion.standard,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: selected ? MkColors.selected : Colors.transparent,
              borderRadius: BorderRadius.circular(MkRadius.inner),
              border: Border.all(
                color: selected ? MkColors.selectedBorder : Colors.transparent,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? MkColors.gold : MkColors.textMuted,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: selected ? MkColors.textPrimary : MkColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------- actions menu

  /// The Actions menu button, pinned full-width at the bottom of the
  /// sidebar (Mahesh, Dec 8, 2026 — in v1.1.3/v1.1.4 it sat at the
  /// right end of the list pane's toolbar row; his annotated
  /// screenshot crossed it out there and drew it at the bottom-left
  /// instead). There is no separate top bar strip (the v1.1.2 bar was
  /// a tall, empty strip once the brand text moved out of it): the
  /// panes start directly under the window title bar, and the brand
  /// lives exactly once, in the sidebar header. Settings, Security
  /// Center, Backup & Restore, Export to Excel and About live in this
  /// menu so the sidebar's scrolling list carries only item
  /// navigation. The button is styled in the sidebar's language:
  /// panel-light tone, element radius, gold/cream content.
  Widget _actionsButton() {
    return PopupMenuButton<String>(
      color: MkColors.panelLight,
      tooltip: 'Actions',
      onSelected: _onActionSelected,
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: 'settings',
          child: Row(
            children: [
              Icon(Icons.tune, size: 18),
              SizedBox(width: 12),
              Text('Settings'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'theme',
          child: Row(
            children: [
              Icon(
                MkColors.isLight
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                size: 18,
              ),
              const SizedBox(width: 12),
              Text(
                MkColors.isLight
                    ? 'Switch to Dark theme'
                    : 'Switch to Light theme',
              ),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'security',
          child: Row(
            children: [
              Icon(Icons.shield_outlined, size: 18),
              SizedBox(width: 12),
              Text('Security Center'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'backup',
          child: Row(
            children: [
              Icon(Icons.cloud_upload_outlined, size: 18),
              SizedBox(width: 12),
              Text('Backup & Restore'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'export',
          child: Row(
            children: [
              Icon(Icons.table_view_outlined, size: 18),
              SizedBox(width: 12),
              Text('Export to Excel'),
            ],
          ),
        ),
        PopupMenuDivider(),
        PopupMenuItem(
          value: 'about',
          child: Row(
            children: [
              Icon(Icons.info_outline, size: 18),
              SizedBox(width: 12),
              Text('About / Check for updates'),
            ],
          ),
        ),
      ],
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: MkColors.panelLight,
          borderRadius: BorderRadius.circular(MkRadius.element),
          border: Border.all(color: MkColors.cardBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.more_horiz, size: 18, color: MkColors.gold),
            SizedBox(width: 7),
            Text(
              'Actions',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Spacer(),
            Icon(Icons.arrow_drop_down, size: 18),
          ],
        ),
      ),
    );
  }

  void _onActionSelected(String value) {
    switch (value) {
      case 'settings':
        // The pushed route leaves the MK screen's local theme behind, so
        // carry the MK theme (Astryx tokens, Segoe UI) into Preferences
        // explicitly — it should read as part of the same app.
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => Theme(
              data: mkVaultThemeFor(light: MkColors.isLight),
              child: PreferencesScreen(),
            ),
          ),
        );
      case 'theme':
        _setTheme(!MkColors.isLight);
      case 'security':
        _select(_MkView.security);
      case 'backup':
        _select(_MkView.backup);
      case 'export':
        _exportExcel();
      case 'about':
        AuthPassAboutDialog.openDialog(context);
    }
  }

  // --------------------------------------------------------------- sidebar

  Widget _sidebar() {
    final live = _liveEntries;
    final trashed = _allEntries.where(mkIsTrashed).length;
    final notes = live.where((e) => mkTypeOf(e) == MkItemType.note).length;
    final cards = live.where((e) => mkTypeOf(e) == MkItemType.card).length;
    final keys = live.where((e) => mkTypeOf(e) == MkItemType.apiKey).length;
    final ids = live.where((e) => mkTypeOf(e) == MkItemType.idDoc).length;

    return Container(
      width: 262,
      color: MkColors.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: MkColors.goldGradient,
                    borderRadius: BorderRadius.circular(MkRadius.element),
                  ),
                  child: const Icon(
                    Icons.lock,
                    color: Color(0xFF1A1408),
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MK Vault',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          'OFFLINE',
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 9.5,
                            letterSpacing: 2.5,
                          ),
                        ),
                        SizedBox(width: 6),
                        Icon(
                          Icons.circle,
                          size: 7,
                          color: MkColors.gold,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _sideItem(
                  icon: Icons.grid_view,
                  label: 'All Items',
                  count: live.length,
                  selected: _view == _MkView.all,
                  onTap: () => _select(_MkView.all),
                ),
                _sideItem(
                  icon: Icons.star_border,
                  label: 'Favorites',
                  count: live.where(mkIsFavorite).length,
                  selected: _view == _MkView.favorites,
                  onTap: () => _select(_MkView.favorites),
                ),
                _sideItem(
                  icon: Icons.schedule,
                  label: 'Recent',
                  count: _recentEntries().length,
                  selected: _view == _MkView.recent,
                  onTap: () => _select(_MkView.recent),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(8, 16, 8, 6),
                  child: Text(
                    'CATEGORIES',
                    style: TextStyle(
                      color: MkColors.textMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.3,
                    ),
                  ),
                ),
                for (final group in _categories)
                  _sideItem(
                    icon: _categoryIcon(group.name.get() ?? ''),
                    label: group.name.get() ?? 'Category',
                    count: _countIn(group),
                    selected: _view == _MkView.group && _group == group,
                    onTap: () => _select(_MkView.group, group: group),
                  ),
                InkWell(
                  onTap: _addCategory,
                  borderRadius: BorderRadius.circular(MkRadius.element),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: Row(
                      children: [
                        Icon(Icons.add, size: 19, color: MkColors.gold),
                        SizedBox(width: 12),
                        Text(
                          'Add Category',
                          style: TextStyle(color: MkColors.gold),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 16),
                _sideItem(
                  icon: Icons.note_outlined,
                  label: 'Secure Notes',
                  count: notes,
                  selected: _view == _MkView.type && _type == MkItemType.note,
                  onTap: () => _select(_MkView.type, type: MkItemType.note),
                ),
                _sideItem(
                  icon: Icons.credit_card_outlined,
                  label: 'Cards & Identities',
                  count: cards,
                  selected: _view == _MkView.type && _type == MkItemType.card,
                  onTap: () => _select(_MkView.type, type: MkItemType.card),
                ),
                _sideItem(
                  icon: Icons.code,
                  label: 'API / SSH Keys',
                  count: keys,
                  selected: _view == _MkView.type && _type == MkItemType.apiKey,
                  onTap: () => _select(_MkView.type, type: MkItemType.apiKey),
                ),
                _sideItem(
                  icon: Icons.badge_outlined,
                  label: 'IDs & Govt Records',
                  count: ids,
                  selected: _view == _MkView.type && _type == MkItemType.idDoc,
                  onTap: () => _select(_MkView.type, type: MkItemType.idDoc),
                ),
                _sideItem(
                  icon: Icons.delete_outline,
                  label: 'Trash',
                  count: trashed,
                  selected: _view == _MkView.trash,
                  onTap: () => _select(_MkView.trash),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: _themeToggle(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: _actionsButton(),
          ),
        ],
      ),
    );
  }

  IconData _categoryIcon(String name) => switch (name.toLowerCase()) {
    'social' => Icons.people_outline,
    'ott' => Icons.play_arrow_outlined,
    'banking' => Icons.account_balance_outlined,
    'work' => Icons.work_outline,
    'shopping' => Icons.shopping_cart_outlined,
    'gmail' => Icons.mail_outline,
    _ => Icons.folder_outlined,
  };

  Widget _sideItem({
    required IconData icon,
    required String label,
    int? count,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(MkRadius.element),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MkRadius.element),
          child: AnimatedContainer(
            duration: MkMotion.fast,
            curve: MkMotion.standard,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? MkColors.selected : Colors.transparent,
              borderRadius: BorderRadius.circular(MkRadius.element),
              border: Border.all(
                color: selected ? MkColors.selectedBorder : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? MkColors.goldLight : MkColors.textMuted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      color: selected
                          ? MkColors.textPrimary
                          : MkColors.textMuted,
                    ),
                  ),
                ),
                if (count != null)
                  Text(
                    '$count',
                    style: TextStyle(
                      color: MkColors.textMuted,
                      fontSize: 11.5,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------- list pane

  Widget _listPane() {
    final entries = _visibleEntries;
    final rows = _rowsFor(entries);
    final categoryNames = {
      for (final e in _liveEntries) mkCategoryOf(e),
    }.toList()..sort();
    return Container(
      color: MkColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: MkColors.panelLight,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: MkColors.cardBorder),
                  ),
                  child: DropdownButton<String?>(
                    value: _categoryFilter,
                    underline: const SizedBox(),
                    hint: const Text('All Categories'),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('All Categories'),
                      ),
                      for (final name in categoryNames)
                        DropdownMenuItem<String?>(
                          value: name,
                          child: Text(name),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _categoryFilter = value),
                  ),
                ),
                const SizedBox(width: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: MkColors.goldGradient,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      foregroundColor: const Color(0xFF1A1408),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                    ),
                    onPressed: _addItem,
                    icon: const Icon(Icons.add, size: 19),
                    label: const Text(
                      'Add Item',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Row(
              children: [
                const Spacer(),
                Text(
                  'Sort: ${_sortByName ? 'Name' : 'Updated'}',
                  style: TextStyle(
                    color: MkColors.textMuted,
                    fontSize: 11.5,
                  ),
                ),
                PopupMenuButton<bool>(
                  icon: const Icon(Icons.arrow_drop_down),
                  onSelected: (byName) => setState(() => _sortByName = byName),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: true, child: Text('Name')),
                    PopupMenuItem(value: false, child: Text('Updated')),
                  ],
                ),
                IconButton(
                  icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
                  tooltip: _grid ? 'List view' : 'Grid view',
                  onPressed: () => setState(() => _grid = !_grid),
                ),
              ],
            ),
          ),
          Expanded(
            // The three shapes of the pane crossfade into each
            // other on the moderate band; a filter change that
            // keeps the same shape keeps the same key too, so the
            // list itself never animates while it is only sorting.
            child: AnimatedSwitcher(
              duration: MkMotion.effective(context, MkMotion.moderate),
              switchInCurve: MkMotion.enter,
              switchOutCurve: MkMotion.exit,
              child: rows.isEmpty
                  ? KeyedSubtree(
                      key: const ValueKey('mk-list-empty'),
                      child: _listEmptyState(),
                    )
                  : _grid
                  ? KeyedSubtree(
                      key: const ValueKey('mk-list-grid'),
                      child: GridView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 16,
                              mainAxisSpacing: 16,
                              childAspectRatio: 1.8,
                            ),
                        itemCount: rows.length + 1,
                        itemBuilder: (context, index) => index == rows.length
                            ? _addGridCard()
                            : _gridCard(rows[index]),
                      ),
                    )
                  : KeyedSubtree(
                      key: const ValueKey('mk-list-rows'),
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: rows.length,
                        itemBuilder: (context, index) =>
                            _rowCard(rows[index]),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowCard(_MkRow row, {bool compact = false}) => row.isService
      ? _serviceCard(row.group!, compact: compact)
      : _itemCard(row.entry!, compact: compact);

  /// The composed empty state of the item list (the Proton Pass and
  /// Apple pattern): a quiet icon tile, one short line, and — outside
  /// the Trash — the add action itself.
  Widget _listEmptyState() {
    final isTrash = _view == _MkView.trash;
    return Center(
      child: MkEntrance(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
            decoration: BoxDecoration(
              color: MkColors.panelLight,
              borderRadius: BorderRadius.circular(MkRadius.container),
              border: Border.all(color: MkColors.cardBorder),
            ),
            child: Icon(
              isTrash ? Icons.delete_outline : Icons.inbox_outlined,
              size: 26,
              color: MkColors.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isTrash ? 'Trash is empty.' : 'Nothing here yet',
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          if (!isTrash) ...[
            const SizedBox(height: 6),
            Text(
              'Add the first item to this view.',
              style: TextStyle(color: MkColors.textMuted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _addItem,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add Item'),
            ),
          ],
          ],
        ),
      ),
    );
  }

  /// The shared card shell of the item list: brand tile, title,
  /// subtitle, optional trailing widget. The selection wash animates
  /// with the motion tokens instead of snapping.
  Widget _cardShell({
    required KdbxEntry tileEntry,
    required String title,
    required String subtitle,
    required bool selected,
    required VoidCallback onTap,
    required bool compact,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(MkRadius.container),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MkRadius.container),
          child: AnimatedContainer(
            duration: MkMotion.fast,
            curve: MkMotion.standard,
            padding: EdgeInsets.all(compact ? 12 : 16),
            decoration: BoxDecoration(
              color: selected ? MkColors.selected : MkColors.card,
              borderRadius: BorderRadius.circular(MkRadius.container),
              border: Border.all(
                color: selected ? MkColors.selectedBorder : MkColors.cardBorder,
              ),
            ),
            child: Row(
              children: [
                MkBrandTile(entry: tileEntry, size: compact ? 36 : 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: MkColors.textMuted,
                          fontSize: 11.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemCard(KdbxEntry entry, {bool compact = false}) {
    final updated = entry.times.lastModificationTime.get();
    final date = updated != null
        ? DateFormat('dd MMM yyyy').format(updated)
        : null;
    final username = mkTypeOf(entry) == MkItemType.login
        ? mkGet(entry, KdbxKeyCommon.USER_NAME)
        : '';
    // Apple Passwords puts the username on a login's second line — the
    // most useful fact about it at a glance. Other types keep the
    // category there; the date follows when there is room.
    final subtitle = username.isNotEmpty
        ? (compact || date == null ? username : '$username  •  $date')
        : (compact || date == null
              ? mkCategoryOf(entry)
              : '${mkCategoryOf(entry)}  •  $date');
    return _cardShell(
      tileEntry: entry,
      title: entry.label ?? 'Untitled',
      subtitle: subtitle,
      selected: _selected == entry,
      onTap: () => setState(() => _selected = entry),
      compact: compact,
      trailing: IconButton(
        icon: Icon(
          mkIsFavorite(entry) ? Icons.star : Icons.star_border,
          color: mkIsFavorite(entry) ? MkColors.gold : MkColors.textMuted,
          size: 20,
        ),
        onPressed: () async {
          mkSetFavorite(entry, !mkIsFavorite(entry));
          setState(() {});
          await _saveAll();
        },
      ),
    );
  }

  /// The list card of a grouped service: one row for all its accounts.
  Widget _serviceCard(MkServiceGroup group, {bool compact = false}) {
    DateTime? latest;
    for (final account in group.accounts) {
      final t = account.times.lastModificationTime.get();
      if (t != null && (latest == null || t.isAfter(latest))) {
        latest = t;
      }
    }
    final date = latest != null
        ? DateFormat('dd MMM yyyy').format(latest)
        : null;
    final base = '${group.accounts.length} accounts  •  ${group.category}';
    return _cardShell(
      tileEntry: group.primary,
      title: group.name,
      subtitle: compact || date == null ? base : '$base  •  $date',
      selected: _selected != null && group.contains(_selected!),
      onTap: () => setState(() => _selected = group.primary),
      compact: compact,
    );
  }

  /// The grid card of the second Gemini reference: brand tile and
  /// favourite star on top, title and subtitle, the small gold
  /// strength meter of the first reference, and a row of quick-action
  /// chips (Copy Username / Copy Password / the live 2FA chip /
  /// Open). The selected card is gold tinted and says so.
  Widget _gridCard(_MkRow row) {
    final entry = row.isService ? row.group!.primary : row.entry!;
    final selected = row.isService
        ? (_selected != null && row.group!.contains(_selected!))
        : _selected == entry;
    final title = row.isService ? row.group!.name : (entry.label ?? 'Untitled');
    final username = mkGet(entry, KdbxKeyCommon.USER_NAME);
    final password = mkGet(entry, KdbxKeyCommon.PASSWORD);
    final url = mkGet(entry, KdbxKeyCommon.URL);
    final hasOtp = mkOtpSecret(entry).isNotEmpty;
    final subtitle = row.isService
        ? '${row.group!.accounts.length} accounts  •  ${row.group!.category}'
        : username.isNotEmpty
        ? username
        : mkCategoryOf(entry);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(MkRadius.container),
      child: InkWell(
        onTap: () => setState(() => _selected = entry),
        borderRadius: BorderRadius.circular(MkRadius.container),
        child: AnimatedContainer(
          duration: MkMotion.fast,
          curve: MkMotion.standard,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: selected ? MkColors.selected : MkColors.card,
            borderRadius: BorderRadius.circular(MkRadius.container),
            border: Border.all(
              color: selected ? MkColors.selectedBorder : MkColors.cardBorder,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MkBrandTile(entry: entry, size: 46),
                  const Spacer(),
                  if (!row.isService)
                    IconButton(
                      icon: Icon(
                        mkIsFavorite(entry) ? Icons.star : Icons.star_border,
                        color: mkIsFavorite(entry)
                            ? MkColors.gold
                            : MkColors.textMuted,
                        size: 20,
                      ),
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () async {
                        mkSetFavorite(entry, !mkIsFavorite(entry));
                        setState(() {});
                        await _saveAll();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(color: MkColors.textMuted, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (password.isNotEmpty) ...[
                const SizedBox(height: 10),
                _strengthMeter(password),
              ],
              const Spacer(),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (username.isNotEmpty)
                    MkQuickChip(
                      icon: Icons.copy_outlined,
                      label:
                          mkTypeOf(entry) == MkItemType.login &&
                              username.contains('@')
                          ? 'Copy Email'
                          : 'Copy Username',
                      onTap: () =>
                          MkClipboard.copy(context, username, 'Username'),
                    ),
                  if (password.isNotEmpty)
                    MkQuickChip(
                      icon: Icons.key_outlined,
                      label: 'Copy Password',
                      onTap: () =>
                          MkClipboard.copy(context, password, 'Password'),
                    ),
                  if (hasOtp) MkOtpChip(entry: entry),
                  if (url.isNotEmpty)
                    MkQuickChip(
                      icon: Icons.open_in_new,
                      label: 'Open',
                      onTap: () => mkOpenUrl(context, url),
                    ),
                  if (selected)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 8,
                            color: MkColors.gold,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Selected',
                            style: TextStyle(
                              color: MkColors.gold,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The small gold strength meter of the first Gemini reference's
  /// list cards: a short track, filled by the password's strength.
  Widget _strengthMeter(String password) {
    final fraction = mkPasswordIsStrong(password)
        ? 1.0
        : mkPasswordIsWeak(password)
        ? 0.25
        : 0.55;
    return Container(
      width: 44,
      height: 4,
      decoration: BoxDecoration(
        color: MkColors.cardBorder,
        borderRadius: BorderRadius.circular(MkRadius.full),
      ),
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: fraction,
        child: Container(
          decoration: BoxDecoration(
            color: MkColors.gold,
            borderRadius: BorderRadius.circular(MkRadius.full),
          ),
        ),
      ),
    );
  }

  /// The dashed "Add New Account" card that closes the grid (second
  /// Gemini reference).
  Widget _addGridCard() {
    return MkDashedBox(
      onTap: _addItem,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, size: 19, color: MkColors.gold),
            const SizedBox(width: 8),
            Text(
              'Add New Account',
              style: TextStyle(
                color: MkColors.gold,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyDetail() {
    return Container(
      color: MkColors.panel,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                gradient: MkColors.goldGradient,
                borderRadius: BorderRadius.circular(MkRadius.container),
                boxShadow: MkShadows.med,
              ),
              child: const Icon(
                Icons.lock,
                color: Color(0xFF1A1408),
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No item selected',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Select an item to see its details.',
              style: TextStyle(color: MkColors.textMuted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------- security view

  Widget _securityView() {
    final entries = _liveEntries;
    final passwords = [
      for (final e in entries) mkGet(e, KdbxKeyCommon.PASSWORD),
    ].where((p) => p.isNotEmpty).toList();
    final strong = passwords.where(mkPasswordIsStrong).length;
    final weak = passwords.where(mkPasswordIsWeak).length;
    final seen = <String>{};
    var duplicates = 0;
    for (final password in passwords) {
      if (!seen.add(password)) {
        duplicates++;
      }
    }
    final expiring = mkExpiryWatch(entries);
    return Container(
      color: MkColors.background,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Security Center',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Password health and everything that is about to expire. '
            'All checks run on this device only.',
            style: TextStyle(color: MkColors.textMuted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _statCard('Saved', '${entries.length}', Icons.bookmark_outline),
              _statCard(
                'Strong',
                '$strong',
                Icons.verified_outlined,
                color: MkColors.success,
              ),
              _statCard(
                'Weak',
                '$weak',
                Icons.warning_amber_outlined,
                color: MkColors.danger,
              ),
              _statCard(
                'Duplicate',
                '$duplicates',
                Icons.copy_all_outlined,
                color: MkColors.gold,
              ),
            ],
          ),
          const SizedBox(height: 24),
          const MkSectionHeader(
            icon: Icons.schedule_outlined,
            title: 'Expiry watch',
          ),
          const SizedBox(height: 10),
          if (expiring.isEmpty)
            Text(
              'Nothing expires in the next 90 days.',
              style: TextStyle(color: MkColors.textMuted),
            )
          else
            for (final item in expiring)
              Card(
                child: ListTile(
                  leading: MkBrandTile(entry: item.entry, size: 36),
                  title: Text(item.entry.label ?? 'Untitled'),
                  subtitle: Text(
                    '${item.fieldLabel} — '
                    '${DateFormat('dd MMM yyyy').format(item.date)}',
                  ),
                  trailing: Text(
                    item.daysLeft < 0
                        ? 'Expired ${-item.daysLeft} d ago'
                        : item.daysLeft == 0
                        ? 'Expires today'
                        : '${item.daysLeft} days left',
                    style: TextStyle(
                      color: item.daysLeft < 30
                          ? MkColors.danger
                          : MkColors.gold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => setState(() {
                    _view = _MkView.all;
                    _selected = item.entry;
                  }),
                ),
              ),
        ],
      ),
    );
  }

  Widget _statCard(
    String label,
    String value,
    IconData icon, {
    Color? color,
  }) {
    final statColor = color ?? MkColors.textPrimary;
    return Expanded(
      child: Card(
        margin: const EdgeInsets.only(right: 12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
          child: Column(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: statColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(MkRadius.element),
                ),
                child: Icon(icon, color: statColor, size: 21),
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: statColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(color: MkColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ backup view

  Widget _backupView() {
    return Container(
      color: MkColors.background,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            'Backup & Restore',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Every time the vault is saved, a copy of the encrypted vault '
            'file is kept next to it. The last 10 copies are kept.',
            style: TextStyle(color: MkColors.textMuted),
          ),
          const SizedBox(height: 16),
          for (final file in _files) _backupSection(file),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.table_view_outlined),
              title: const Text('Export to Excel (.xlsx)'),
              subtitle: const Text(
                'One sheet per category, for viewing and printing.',
              ),
              trailing: FilledButton(
                onPressed: _exportExcel,
                child: const Text('Export'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _backupSection(KdbxFile file) {
    final source = _bloc.fileForKdbxFile(file).fileSource;
    final local = MkVaultServices.localFileFor(source);
    if (local == null) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.cloud_off_outlined),
          title: Text('This vault is not stored as a local file.'),
          subtitle: Text('Rolling backups only work for local vault files.'),
        ),
      );
    }
    final dir = MkVaultServices.backupDir(local);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.folder_outlined, color: MkColors.gold),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    local.path,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                FilledButton.icon(
                  onPressed: () async {
                    await MkVaultServices.createBackup(local);
                    if (mounted) {
                      setState(() {});
                    }
                  },
                  icon: const Icon(Icons.backup_outlined, size: 18),
                  label: const Text('Back up now'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Backups: ${dir.path}',
              style: TextStyle(
                color: MkColors.textMuted,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<io.File>>(
              future: MkVaultServices.listBackups(dir),
              builder: (context, snapshot) {
                final backups = snapshot.data ?? const <io.File>[];
                if (backups.isEmpty) {
                  return Text(
                    'No backups yet. Save the vault once and the first '
                    'copy appears here.',
                    style: TextStyle(color: MkColors.textMuted),
                  );
                }
                return Column(
                  children: [
                    for (final backup in backups)
                      ListTile(
                        dense: true,
                        leading: const Icon(Icons.history, size: 19),
                        title: Text(path.basename(backup.path)),
                        subtitle: Text(
                          '${(backup.statSync().size / 1024).toStringAsFixed(0)} KB',
                        ),
                        trailing: TextButton(
                          onPressed: () => _restoreBackup(local, backup),
                          child: const Text('Restore'),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _restoreBackup(io.File vaultFile, io.File backup) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore this backup?'),
        content: Text(
          'The current vault file will be replaced by '
          '"${path.basename(backup.path)}" and the vault will be locked. '
          'Anything saved after that backup was taken will be lost.',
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
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirm != true) {
      return;
    }
    // Keep a safety copy of the current state before overwriting it.
    await MkVaultServices.createBackup(vaultFile);
    await backup.copy(vaultFile.path);
    await _lock();
  }

  Future<void> _exportExcel() async {
    final warn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export to Excel?'),
        content: const Text(
          'The Excel file is NOT encrypted. Anyone who opens it can read '
          'every password in plain text.\n\n'
          'Use it for viewing and printing only. Your real backup stays '
          'the encrypted vault file.',
        ),
        actions: [
          // Focus starts on the safe action, never on the risky
          // one, so an absent-minded Enter is harmless.
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Export anyway'),
          ),
        ],
      ),
    );
    if (warn != true || _files.isEmpty || !mounted) {
      return;
    }
    final byCategory = <String, List<KdbxEntry>>{};
    for (final entry in _liveEntries) {
      byCategory.putIfAbsent(mkCategoryOf(entry), () => []).add(entry);
    }
    final source = _bloc.fileForKdbxFile(_files.first).fileSource;
    final local = MkVaultServices.localFileFor(source);
    if (local == null) {
      return;
    }
    final out = await MkVaultServices.exportExcel(local, byCategory);
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Excel file written to ${out.path}'),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  // -------------------------------------------------------------- status bar

  Widget _statusBar() {
    final dirty = _files.any((f) => f.isDirty);
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: MkColors.panel,
        border: Border(top: BorderSide(color: MkColors.borderSubtle)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Icon(Icons.lock_outline, size: 15, color: MkColors.textMuted),
          const SizedBox(width: 7),
          Text(
            'Vault encrypted (AES-256)',
            style: TextStyle(color: MkColors.textMuted, fontSize: 11.5),
          ),
          _statusDivider(),
          Icon(Icons.wifi_off, size: 15, color: MkColors.textMuted),
          const SizedBox(width: 7),
          Text(
            'Offline',
            style: TextStyle(color: MkColors.textMuted, fontSize: 11.5),
          ),
          _statusDivider(),
          Icon(
            Icons.schedule,
            size: 15,
            color: MkColors.textMuted,
          ),
          const SizedBox(width: 7),
          Text(
            'Auto-lock in 5 min',
            style: TextStyle(color: MkColors.textMuted, fontSize: 11.5),
          ),
          const Spacer(),
          if (dirty)
            Padding(
              padding: EdgeInsets.only(right: 10),
              child: Text(
                'Unsaved changes',
                style: TextStyle(color: MkColors.gold, fontSize: 11.5),
              ),
            ),
          TextButton.icon(
            onPressed: _saveAll,
            icon: const Icon(Icons.save_outlined, size: 16),
            label: const Text('Save'),
          ),
          const SizedBox(width: 4),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: MkColors.goldGradient,
              borderRadius: BorderRadius.circular(MkRadius.inner),
            ),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF1A1408),
                minimumSize: const Size(0, 28),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: _lock,
              icon: const Icon(Icons.lock_outline, size: 15),
              label: const Text(
                'Lock Vault',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusDivider() => Container(
    width: 1,
    height: 16,
    margin: const EdgeInsets.symmetric(horizontal: 12),
    color: MkColors.cardBorder,
  );
}

class _AddChoice {
  const _AddChoice({required this.type, required this.title, this.group});

  final MkItemType type;
  final String title;
  final KdbxGroup? group;
}

/// First step of Add Item: pick the item type, a title and the category.
///
/// When the add was started from inside a category or a type view,
/// [lockedType] and [lockedGroup] carry that context: the dialog then
/// shows the one type and category it will use instead of the full
/// generic chooser, and the edit form that follows shows exactly that
/// type's fields (Social → login fields, Banking → card fields,
/// IDs & Govt Records → ID fields).
class _AddItemDialog extends StatefulWidget {
  const _AddItemDialog({this.lockedType, this.lockedGroup});

  final MkItemType? lockedType;
  final KdbxGroup? lockedGroup;

  @override
  State<_AddItemDialog> createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<_AddItemDialog> {
  late MkItemType _type;
  final TextEditingController _title = TextEditingController();
  KdbxGroup? _group;

  @override
  void initState() {
    super.initState();
    _type = widget.lockedType ?? MkItemType.login;
    _group = widget.lockedGroup;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<KdbxBloc>();
    final file = bloc.openedFilesKdbx.first;
    final groups = file.body.rootGroup.getAllGroups();
    final locked = widget.lockedType != null;
    return AlertDialog(
      title: const Text('Add Item'),
      content: SizedBox(
        width: 430,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (locked)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: MkColors.panelLight,
                  borderRadius: BorderRadius.circular(MkRadius.element),
                  border: Border.all(color: MkColors.cardBorder),
                ),
                child: Row(
                  children: [
                    Icon(_type.icon, size: 20, color: MkColors.gold),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _type.label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          widget.lockedGroup != null
                              ? 'in ${widget.lockedGroup!.name.get() ?? 'category'}'
                              : 'top level',
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final type in MkItemType.values)
                    ChoiceChip(
                      label: Text(type.label),
                      avatar: Icon(type.icon, size: 16),
                      selected: _type == type,
                      onSelected: (_) => setState(() => _type = type),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Title (for example "Gmail — Personal")',
              ),
            ),
            if (!locked) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<KdbxGroup?>(
                initialValue: _group,
                decoration: const InputDecoration(labelText: 'Category'),
                items: [
                  DropdownMenuItem<KdbxGroup?>(
                    value: null,
                    child: Text(
                      '${file.body.rootGroup.name.get() ?? 'Vault'} (top level)',
                    ),
                  ),
                  for (final group in groups)
                    if (group != file.recycleBin)
                      DropdownMenuItem<KdbxGroup?>(
                        value: group,
                        child: Text(
                          group.breadcrumbs
                              .map((g) => g.name.get() ?? '')
                              .join(' / '),
                        ),
                      ),
                ],
                onChanged: (group) => setState(() => _group = group),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(
            _AddChoice(
              type: _type,
              title: _title.text.trim().isEmpty
                  ? 'Untitled'
                  : _title.text.trim(),
              group: _group,
            ),
          ),
          child: const Text('Continue'),
        ),
      ],
    );
  }
}
