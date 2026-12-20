import 'dart:async';

import 'package:authpass/ui/screens/mk_vault/mk_fields.dart';
import 'package:authpass/ui/screens/mk_vault/mk_theme.dart';
import 'package:authpass/utils/base32utils.dart';
import 'package:authpass/utils/otpauth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kdbx/kdbx.dart';
import 'package:logging/logging.dart';
import 'package:otp/otp.dart' as otp_lib;
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:string_literal_finder_annotations/string_literal_finder_annotations.dart';
import 'package:url_launcher/url_launcher.dart';

final _logger = Logger('mk_vault_widgets');

/// Copies [text] and clears the clipboard again after 30 seconds, unless
/// the user has copied something else in the meantime.
class MkClipboard {
  static Timer? _timer;
  static String? _lastCopied;

  static Future<void> copy(
    BuildContext context,
    String text,
    String label,
  ) async {
    await Clipboard.setData(ClipboardData(text: text));
    _lastCopied = text;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 30), () async {
      if (_lastCopied != text) {
        return;
      }
      final current = await Clipboard.getData(Clipboard.kTextPlain);
      if (current?.text == text) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
      _lastCopied = null;
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$label copied. Clipboard clears in 30 seconds.'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
}

/// The one entrance of the MK screens: [child] fades in while it
/// rises a few pixels, once, when it first mounts. Used by the
/// unlock screen and the empty states, the places that appear as a
/// whole rather than change in place. Only opacity and transform
/// move, so the animation stays on the compositor. When the OS
/// asks for reduced motion the child simply starts at its final
/// state. [delay] staggers a group of entrances.
class MkEntrance extends StatefulWidget {
  const MkEntrance({super.key, required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<MkEntrance> createState() => _MkEntranceState();
}

class _MkEntranceState extends State<MkEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: MkMotion.moderate,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: MkMotion.enter,
  );
  Timer? _delayTimer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) {
      return;
    }
    _started = true;
    if (MkMotion.reducedMotion(context)) {
      _controller.value = 1;
      return;
    }
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) {
          _controller.forward();
        }
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      child: widget.child,
      builder: (context, child) {
        final t = _curve.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child),
        );
      },
    );
  }
}

/// Brand colours for well known services, matched against the item title
/// and its website. Anything unknown falls back to a letter tile.
@NonNls
const Map<String, Color> _brandColors = {
  'gmail': Color(0xFFD44638),
  'google': Color(0xFF4285F4),
  'microsoft': Color(0xFF00A4EF),
  'outlook': Color(0xFF0072C6),
  'netflix': Color(0xFFB00610),
  'amazon': Color(0xFFB96A00),
  'linkedin': Color(0xFF0A66C2),
  'github': Color(0xFF24292E),
  'rbc': Color(0xFF003DA5),
  'facebook': Color(0xFF1877F2),
  'instagram': Color(0xFFC13584),
  'spotify': Color(0xFF1DB954),
  'apple': Color(0xFF555555),
  'paypal': Color(0xFF003087),
  'youtube': Color(0xFFCC0000),
  'dropbox': Color(0xFF0061FF),
  'bmo': Color(0xFF0075BE),
  'td bank': Color(0xFF00A651),
  'hdfc': Color(0xFF004C8F),
  'rogers': Color(0xFFDA291C),
  'cox': Color(0xFF0B5394),
  'chatgpt': Color(0xFF0E7A5F),
  'openai': Color(0xFF0E7A5F),
  'Muse': Color(0xFFB4552D),
  'airbnb': Color(0xFFFF5A5F),
  'costco': Color(0xFF005DAA),
};

/// The rounded icon tile shown on cards and in the detail panel: the real
/// website icon when AuthPass has one cached for the entry (its own custom
/// icon), a brand coloured letter tile for known services, a type glyph
/// otherwise.
class MkBrandTile extends StatelessWidget {
  const MkBrandTile({super.key, required this.entry, this.size = 52});

  final KdbxEntry entry;
  final double size;

  @override
  Widget build(BuildContext context) {
    final customIcon = entry.customIcon;
    if (customIcon != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: MkColors.panelLight,
          borderRadius: BorderRadius.circular(_tileRadius(size)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.memory(
          customIcon.data,
          width: size,
          height: size,
          fit: BoxFit.contain,
        ),
      );
    }
    final title = entry.label ?? '';
    final url = mkGet(entry, KdbxKeyCommon.URL).toLowerCase();
    final haystack = '${title.toLowerCase()} $url';
    Color? brandColor;
    for (final brand in _brandColors.entries) {
      if (haystack.contains(brand.key)) {
        brandColor = brand.value;
        break;
      }
    }
    final type = mkTypeOf(entry);
    final Color bg;
    final Widget child;
    if (brandColor != null) {
      bg = brandColor;
      child = Text(
        _initials(title),
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      );
    } else {
      bg = MkColors.panelLight;
      child = Icon(
        type.icon,
        color: MkColors.gold,
        size: size * 0.48,
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(_tileRadius(size)),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }

  static String _initials(String title) {
    final words = title.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) {
      return '?';
    }
    if (words.length == 1) {
      return words.first.substring(0, 1).toUpperCase();
    }
    return (words[0].substring(0, 1) + words[1].substring(0, 1)).toUpperCase();
  }
}

/// Tile corners follow the Astryx radius scale by role: element (12)
/// for full size tiles, inner (8) for small ones.
double _tileRadius(double size) =>
    size >= 40 ? MkRadius.element : MkRadius.inner;

/// One field of the detail panel, in the one row pattern of the
/// 1.1.8 form: a small icon tile leads, the label sits small and
/// muted above the value, and the actions (show, copy, open) rest
/// at the right end — copy is never hidden behind a menu (the
/// lesson of Bitwarden's 2026 redesign backlash). Rows carry no
/// border of their own; the group card draws the hairlines between
/// them. Protected values are masked until the eye is tapped, and
/// the reveal crossfades. Copying answers with a brief check glyph
/// where the copy icon sat. An empty field with an [onAdd] renders
/// as a quiet add row ("Add Recovery Email", a plus at the end)
/// instead of a grey "Not set", so stored data always dominates
/// the form visually.
class MkFieldRow extends StatefulWidget {
  const MkFieldRow({
    super.key,
    required this.field,
    required this.value,
    this.trailing,
    this.onAdd,
  });

  final MkField field;
  final String value;
  final Widget? trailing;

  /// Opens the edit form; when set, an empty field renders as an
  /// add row and tapping it (or any filled row action) is the way
  /// in. Filled rows ignore it.
  final VoidCallback? onAdd;

  @override
  State<MkFieldRow> createState() => _MkFieldRowState();
}

class _MkFieldRowState extends State<MkFieldRow> {
  bool _visible = false;
  bool _hovered = false;
  bool _copied = false;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  void _copy(BuildContext context) {
    MkClipboard.copy(context, widget.value, widget.field.label);
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  Widget _iconTile({required bool muted}) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: MkColors.panelLight,
        borderRadius: BorderRadius.circular(MkRadius.inner),
        border: Border.all(color: MkColors.borderSubtle),
      ),
      alignment: Alignment.center,
      child: Icon(
        widget.field.icon,
        size: 17,
        color: muted ? MkColors.textMuted : MkColors.gold,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final value = widget.value;

    if (value.isEmpty && widget.onAdd != null) {
      return InkWell(
        onTap: widget.onAdd,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              _iconTile(muted: true),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Add ${field.label}',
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

    final masked = field.protected && !_visible;
    final display = value.isEmpty
        ? 'Not set'
        : masked
        ? '•' * 14
        : value;
    final reduced = MkMotion.reducedMotion(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: MkMotion.fast,
        curve: MkMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: _hovered ? MkColors.hoverWash : Colors.transparent,
          borderRadius: BorderRadius.circular(MkRadius.element),
        ),
        child: Row(
          children: [
            _iconTile(muted: false),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    field.label,
                    style: TextStyle(
                      color: MkColors.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(
                    duration: reduced ? Duration.zero : MkMotion.quick,
                    switchInCurve: MkMotion.enter,
                    switchOutCurve: MkMotion.exit,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: child,
                    ),
                    child: Align(
                      key: ValueKey<String>(display),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        display,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          letterSpacing: masked ? 2 : null,
                          color: value.isEmpty
                              ? MkColors.textMuted
                              : MkColors.textPrimary,
                        ),
                        maxLines: field.multiline && !masked ? 4 : 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (field.protected && value.isNotEmpty)
              IconButton(
                icon: AnimatedSwitcher(
                  duration: reduced ? Duration.zero : MkMotion.quick,
                  child: Icon(
                    _visible
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    key: ValueKey<bool>(_visible),
                    size: 18,
                  ),
                ),
                tooltip: _visible ? 'Hide' : 'Show',
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => setState(() => _visible = !_visible),
              ),
            if (value.isNotEmpty)
              IconButton(
                icon: AnimatedSwitcher(
                  duration: reduced ? Duration.zero : MkMotion.quick,
                  child: Icon(
                    _copied ? Icons.check : Icons.copy_outlined,
                    key: ValueKey<bool>(_copied),
                    size: 17,
                    color: _copied ? MkColors.success : null,
                  ),
                ),
                tooltip: 'Copy',
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: () => _copy(context),
              ),
            if (widget.trailing != null) widget.trailing!,
          ],
        ),
      ),
    );
  }
}

/// Opens [value] in the system browser, adding https:// when the
/// stored website has no scheme.
Future<void> mkOpenUrl(BuildContext context, String value) async {
  final url = value.contains('://') ? value : 'https://$value';
  final uri = Uri.tryParse(url);
  if (uri == null) {
    return;
  }
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

/// The live OTP heart of the detail panel and the grid cards: parses
/// the entry's TOTP secret, regenerates the code every second and
/// hands code, seconds left and period to [builder]. Renders nothing
/// but an empty box while no usable secret is stored — builders get
/// an empty code and can show their own "not set" state.
class MkOtpCode extends StatefulWidget {
  const MkOtpCode({super.key, required this.entry, required this.builder});

  final KdbxEntry entry;
  final Widget Function(
    BuildContext context,
    String code,
    int secondsLeft,
    int period,
  )
  builder;

  @override
  State<MkOtpCode> createState() => _MkOtpCodeState();
}

class _MkOtpCodeState extends State<MkOtpCode> {
  Timer? _timer;
  String _code = '';
  int _secondsLeft = 0;
  int _period = 30;

  @override
  void initState() {
    super.initState();
    _update();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _update());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  OtpAuth? _parse() {
    final value = mkOtpSecret(widget.entry);
    if (value.isEmpty) {
      return null;
    }
    try {
      if (value.startsWith(OtpAuth.URI_PREFIX)) {
        return OtpAuth.fromUri(Uri.parse(value));
      }
      final fromQuery = OtpAuth.fromQueryString(value);
      if (fromQuery != null) {
        return fromQuery;
      }
      return OtpAuth(secret: base32Decode(value));
    } catch (e, stackTrace) {
      _logger.fine('Unable to parse OTP secret.', e, stackTrace);
      return null;
    }
  }

  void _update() {
    final auth = _parse();
    if (auth == null) {
      if (mounted && _code.isNotEmpty) {
        setState(() => _code = '');
      }
      return;
    }
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      final code = otp_lib.OTP.generateTOTPCodeString(
        base32Encode(auth.secret),
        now,
        algorithm: auth.algorithm,
        length: auth.digits,
        interval: auth.period,
        isGoogle: true,
      );
      final elapsed = (now ~/ 1000) % auth.period;
      if (mounted) {
        setState(() {
          _code = code;
          _period = auth.period;
          _secondsLeft = auth.period - elapsed;
        });
      }
    } catch (e, stackTrace) {
      _logger.fine('Unable to generate OTP code.', e, stackTrace);
    }
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _code, _secondsLeft, _period);
}

/// Groups a six digit code the way both references print it: 482 910.
String mkGroupOtpCode(String code) =>
    code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

/// The security score card of the detail panel (second Gemini
/// reference): a gold ring with the entry's score and its one word
/// verdict. Weak scores answer in the danger colour instead.
class MkSecurityRing extends StatelessWidget {
  const MkSecurityRing({super.key, required this.entry});

  final KdbxEntry entry;

  @override
  Widget build(BuildContext context) {
    final score = mkSecurityScore(entry);
    final label = mkSecurityLabel(score);
    final color = score >= 45 ? MkColors.gold : MkColors.danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      decoration: BoxDecoration(
        color: MkColors.card,
        borderRadius: BorderRadius.circular(MkRadius.container),
        border: Border.all(color: MkColors.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularPercentIndicator(
            radius: 36,
            lineWidth: 5,
            percent: score / 100,
            animation: true,
            animationDuration: 700,
            curve: Curves.easeOutCubic,
            backgroundColor: MkColors.cardBorder,
            progressColor: color,
            center: Text(
              '$score%',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: MkColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '$label Security',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// The 2FA card paired with the security ring (second Gemini
/// reference, with the first reference's countdown ring): the live
/// code in gold, a countdown ring with the seconds, a remaining-time
/// bar, and a copy button. Without a stored secret it says so and
/// points at the edit form.
class MkOtpCard extends StatelessWidget {
  const MkOtpCard({super.key, required this.entry});

  final KdbxEntry entry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 14),
      decoration: BoxDecoration(
        color: MkColors.card,
        borderRadius: BorderRadius.circular(MkRadius.container),
        border: Border.all(color: MkColors.cardBorder),
      ),
      child: MkOtpCode(
        entry: entry,
        builder: (context, code, secondsLeft, period) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Text(
                    '2FA CODE',
                    style: TextStyle(
                      color: MkColors.textMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const Spacer(),
                  if (code.isNotEmpty)
                    IconButton(
                      icon: const Icon(Icons.copy_outlined, size: 17),
                      tooltip: 'Copy code',
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(
                        minWidth: 30,
                        minHeight: 30,
                      ),
                      onPressed: () =>
                          MkClipboard.copy(context, code, 'OTP code'),
                    ),
                ],
              ),
              if (code.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Not set',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: MkColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add the 2FA secret in the edit form and the '
                        'live code appears here.',
                        style: TextStyle(
                          color: MkColors.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        mkGroupOtpCode(code),
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 2,
                          color: MkColors.gold,
                        ),
                      ),
                    ),
                    CircularPercentIndicator(
                      radius: 15,
                      lineWidth: 3,
                      percent: period == 0 ? 0 : secondsLeft / period,
                      backgroundColor: MkColors.cardBorder,
                      progressColor: MkColors.gold,
                      center: Text(
                        '$secondsLeft',
                        style: TextStyle(
                          fontSize: 9.5,
                          color: MkColors.textMuted,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(MkRadius.full),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(
                            begin: period == 0 ? 0 : secondsLeft / period,
                            end: period == 0 ? 0 : secondsLeft / period,
                          ),
                          duration: const Duration(milliseconds: 950),
                          curve: Curves.linear,
                          builder: (context, value, child) =>
                              LinearProgressIndicator(
                                value: value,
                                minHeight: 5,
                                backgroundColor: MkColors.cardBorder,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  MkColors.gold,
                                ),
                              ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${secondsLeft}s remaining',
                        style: TextStyle(
                          color: MkColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// The security zone at the top of the detail body: the score ring
/// and the 2FA card side by side, as the second Gemini reference
/// pairs them. Entries with neither a password nor a 2FA secret get
/// no zone at all.
class MkSecurityZone extends StatelessWidget {
  const MkSecurityZone({super.key, required this.entry});

  final KdbxEntry entry;

  @override
  Widget build(BuildContext context) {
    final hasOtp = mkOtpSecret(entry).isNotEmpty;
    final hasPassword = mkGet(entry, KdbxKeyCommon.PASSWORD).isNotEmpty;
    if (!hasOtp && !hasPassword) {
      return const SizedBox.shrink();
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: MkSecurityRing(entry: entry)),
        if (hasOtp) ...[
          const SizedBox(width: 12),
          Expanded(child: MkOtpCard(entry: entry)),
        ],
      ],
    );
  }
}

/// One quick-action chip of a grid card (second Gemini reference):
/// Copy Username, Copy Password, Open, the live 2FA chip — a small
/// pill with a glyph and a short label.
class MkQuickChip extends StatelessWidget {
  const MkQuickChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MkColors.panelLight,
      borderRadius: BorderRadius.circular(MkRadius.full),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MkRadius.full),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(MkRadius.full),
            border: Border.all(color: MkColors.cardBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13, color: MkColors.gold),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: MkColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The live 2FA chip of a grid card: "2FA: 482 910", tap to copy.
class MkOtpChip extends StatelessWidget {
  const MkOtpChip({super.key, required this.entry});

  final KdbxEntry entry;

  @override
  Widget build(BuildContext context) {
    return MkOtpCode(
      entry: entry,
      builder: (context, code, secondsLeft, period) {
        if (code.isEmpty) {
          return const SizedBox.shrink();
        }
        return MkQuickChip(
          icon: Icons.bolt_outlined,
          label: '2FA: ${mkGroupOtpCode(code)}',
          onTap: () => MkClipboard.copy(context, code, 'OTP code'),
        );
      },
    );
  }
}

/// A box with a dashed rounded border — the "Add New Account" card of
/// the grid and the "Add one more account" bar of the service panel
/// in both references. Flutter has no dashed border, so the dashes
/// are painted.
class MkDashedBox extends StatelessWidget {
  const MkDashedBox({
    super.key,
    required this.child,
    this.onTap,
    this.background,
    this.radius = MkRadius.container,
    this.borderColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final Color? background;
  final double radius;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final box = CustomPaint(
      painter: _DashedRRectPainter(
        color: borderColor ?? MkColors.gold,
        radius: radius,
      ),
      child: child,
    );
    if (onTap == null) {
      return box;
    }
    return Material(
      color: background ?? Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: box,
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ),
      );
    final dashed = Path();
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      const dash = 6.0;
      const gap = 4.0;
      while (distance < metric.length) {
        final end = distance + dash > metric.length
            ? metric.length
            : distance + dash;
        dashed.addPath(metric.extractPath(distance, end), Offset.zero);
        distance += dash + gap;
      }
    }
    canvas.drawPath(dashed, paint);
  }

  @override
  bool shouldRepaint(_DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
