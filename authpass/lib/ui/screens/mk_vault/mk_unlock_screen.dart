import 'dart:async';
import 'dart:math' as math;

import 'package:authpass/bloc/app_data.dart';
import 'package:authpass/bloc/deps.dart';
import 'package:authpass/bloc/kdbx/file_source.dart';
import 'package:authpass/bloc/kdbx/file_source_local.dart';
import 'package:authpass/bloc/kdbx_bloc.dart';
import 'package:authpass/ui/screens/create_file.dart';
import 'package:authpass/ui/screens/main_app_scaffold.dart';
import 'package:authpass/ui/screens/mk_vault/mk_theme.dart';
import 'package:authpass/ui/screens/mk_vault/mk_vault_widgets.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:file_selector/file_selector.dart';
import 'package:kdbx/kdbx.dart';
import 'package:logging/logging.dart';
import 'package:provider/provider.dart';

final _logger = Logger('mk_unlock_screen');

/// MK Vault's open screen (Windows): one centred column — gold lock tile,
/// app name, one line, one master password field, one gold Unlock button.
/// Nothing else. Modelled on the simple reference Mahesh picked, in the
/// locked MK Vault theme.
///
/// The password is checked against the most recently used vault file;
/// "Open a different vault" and "Create a new vault" are the only two
/// secondary actions. When no vault exists yet, creating one becomes the
/// primary action on the same simple screen.
class MkUnlockScreen extends StatefulWidget {
  const MkUnlockScreen({super.key});

  static MaterialPageRoute<void> route() => MaterialPageRoute<void>(
    settings: const RouteSettings(name: '/mkUnlock'),
    builder: (context) => const MkUnlockScreen(),
  );

  @override
  State<MkUnlockScreen> createState() => _MkUnlockScreenState();
}

class _MkUnlockScreenState extends State<MkUnlockScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _password = TextEditingController();

  /// The wrong password shake: three decaying horizontal cycles
  /// over 320 ms, the error pattern of the motion system.
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );
  FileSource? _source;
  List<FileSource> _recentSources = const [];
  String? _error;
  bool _busy = false;
  bool _obscure = true;
  bool _resolvedSource = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_resolvedSource) {
      return;
    }
    _resolvedSource = true;
    final kdbxBloc = context.read<KdbxBloc>();
    if (kdbxBloc.openedFilesKdbx.isNotEmpty) {
      // A vault is already open (for example after an in-app lock that kept
      // the files): go straight to the vault.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(
            context,
          ).pushAndRemoveUntil(MainAppScaffold.route(), (route) => false);
        }
      });
      return;
    }
    final appData = context.read<AppData>();
    final cloudStorageBloc = context.read<Deps>().cloudStorageBloc;
    _recentSources = [
      for (final file in appData.previousFiles.reversed)
        file.toFileSource(cloudStorageBloc),
    ];
    _source = _recentSources.firstOrNull;
  }

  @override
  void dispose() {
    _password.dispose();
    _shake.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    final source = _source;
    if (source == null || _busy) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final kdbxBloc = context.read<KdbxBloc>();
    try {
      final openIt = StreamIterator(
        kdbxBloc.openFileWithPassword(
          source,
          password: _password.text,
          keyFile: null,
          addToQuickUnlock: false,
        ),
      );
      final hasResult = await openIt.moveNext();
      if (!hasResult) {
        throw StateError('Opening the vault produced no result.');
      }
      final fileSource = openIt.current.kdbxOpenedFile!.fileSource;
      unawaited(
        kdbxBloc.continueLoadInBackground(
          openIt,
          debugName: fileSource.displayName,
          fileSource: fileSource,
        ),
      );
      if (!mounted) {
        return;
      }
      await Navigator.of(
        context,
      ).pushAndRemoveUntil(MainAppScaffold.route(), (route) => false);
    } on KdbxInvalidKeyException catch (e, stackTrace) {
      _logger.fine('Invalid master password.', e, stackTrace);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Incorrect master password. Please try again.';
        });
        if (!MkMotion.reducedMotion(context)) {
          _shake.forward(from: 0);
        }
      }
    } on FileAlreadyOpenException catch (e, stackTrace) {
      _logger.fine('File already open.', e, stackTrace);
      if (mounted) {
        await Navigator.of(
          context,
        ).pushAndRemoveUntil(MainAppScaffold.route(), (route) => false);
      }
    } catch (e, stackTrace) {
      _logger.warning('Opening the vault failed.', e, stackTrace);
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not open this vault. ($e)';
        });
      }
    }
  }

  Future<void> _openDifferentVault() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'KeePass database', extensions: ['kdbx']),
      ],
    );
    if (file == null || !mounted) {
      return;
    }
    setState(() {
      _source = FileSourceLocal(
        FileSourceLocal.localFile(file.path),
        uuid: AppDataBloc.createUuid(),
      );
      _error = null;
      _password.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    // The unlock screen follows the same stored Light / Dark choice
    // as the vault (app preferences, default Dark).
    final appData = context.watch<AppData>();
    final light = appData.theme == AppDataTheme.light;
    return Theme(
      data: mkVaultThemeFor(light: light),
      child: Scaffold(
        backgroundColor: MkColors.background,
        body: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: MkEntrance(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 74,
                        height: 74,
                        decoration: BoxDecoration(
                          gradient: MkColors.goldGradient,
                          borderRadius: BorderRadius.circular(
                            MkRadius.container,
                          ),
                          boxShadow: MkShadows.high,
                        ),
                        child: const Icon(
                          Icons.lock,
                          color: Color(0xFF1A1408),
                          size: 37,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'MK Vault',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _source == null
                          ? 'Create a new vault or open an existing one'
                          : 'Enter your master password to unlock',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: MkColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_source != null) ...[
                      if (_recentSources.length > 1)
                        DropdownButtonFormField<FileSource>(
                          initialValue: _source,
                          decoration: const InputDecoration(
                            labelText: 'Vault',
                          ),
                          items: [
                            for (final source in _recentSources)
                              DropdownMenuItem(
                                value: source,
                                child: Text(
                                  source.displayName,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (source) => setState(() {
                            _source = source;
                            _error = null;
                          }),
                        )
                      else
                        Text(
                          _source!.displayName,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: MkColors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      const SizedBox(height: 12),
                      AnimatedBuilder(
                        animation: _shake,
                        builder: (context, child) {
                          final t = _shake.value;
                          final dx = t == 0 || t == 1
                              ? 0.0
                              : math.sin(t * math.pi * 3) * 5 * (1 - t);
                          return Transform.translate(
                            offset: Offset(dx, 0),
                            child: child,
                          );
                        },
                        child: TextField(
                          controller: _password,
                          obscureText: _obscure,
                          autofocus: true,
                          decoration: InputDecoration(
                            hintText: 'Master password',
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                            ),
                          ),
                          onSubmitted: (_) => _unlock(),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: MkColors.danger,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _goldButton(
                        label: 'Unlock',
                        busy: _busy,
                        onPressed: _unlock,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy ? null : _openDifferentVault,
                        child: const Text('Open a different vault'),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(
                                context,
                              ).push(CreateFile.route()),
                        child: const Text('Create a new vault'),
                      ),
                    ] else ...[
                      _goldButton(
                        label: 'Create a new vault',
                        busy: false,
                        onPressed: () =>
                            Navigator.of(context).push(CreateFile.route()),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _openDifferentVault,
                        child: const Text('Open an existing vault'),
                      ),
                    ],
                  ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _goldButton({
    required String label,
    required bool busy,
    required VoidCallback onPressed,
  }) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: MkColors.goldGradient,
        borderRadius: BorderRadius.circular(12),
        boxShadow: MkShadows.med,
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          foregroundColor: const Color(0xFF1A1408),
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(MkRadius.element),
          ),
        ),
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Color(0xFF1A1408),
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
      ),
    );
  }
}
