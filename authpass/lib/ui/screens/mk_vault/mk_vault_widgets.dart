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

/// One field of the detail panel, in the layout the leading password
/// managers converged on (1Password 8, Apple Passwords): the label sits
/// small and muted above the value, rows are separated by hairlines
/// instead of boxes inside boxes, and hovering a row washes it with the
/// state colour while its actions (show, copy) stay visible at the
/// right end — copy is never hidden behind a menu (the lesson of
/// Bitwarden's 2026 redesign backlash). Protected values are masked
/// until the eye is tapped.
class MkFieldRow extends StatefulWidget {
  const MkFieldRow({
    super.key,
    required this.field,
    required this.value,
    this.trailing,
  });

  final MkField field;
  final String value;
  final Widget? trailing;

  @override
  State<MkFieldRow> createState() => _MkFieldRowState();
}

class _MkFieldRowState extends State<MkFieldRow> {
  bool _visible = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final field = widget.field;
    final value = widget.value;
    final masked = field.protected && !_visible;
    final display = value.isEmpty
        ? 'Not set'
        : masked
        ? '•' * 14
        : value;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: MkMotion.fast,
        curve: MkMotion.standard,
        padding: const EdgeInsets.fromLTRB(8, 7, 4, 9),
        decoration: BoxDecoration(
          color: _hovered ? MkColors.hoverWash : Colors.transparent,
          borderRadius: BorderRadius.circular(MkRadius.element),
          border: const Border(
            bottom: BorderSide(color: MkColors.borderSubtle),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(field.icon, size: 15, color: MkColors.textMuted),
                const SizedBox(width: 6),
                Text(
                  field.label,
                  style: const TextStyle(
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
                    display,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: value.isEmpty
                          ? MkColors.textMuted
                          : MkColors.textPrimary,
                    ),
                    maxLines: field.multiline && !masked ? 4 : 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (field.protected && value.isNotEmpty)
                  IconButton(
                    icon: Icon(
                      _visible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 18,
                    ),
                    tooltip: _visible ? 'Hide' : 'Show',
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    onPressed: () => setState(() => _visible = !_visible),
                  ),
                if (value.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.copy_outlined, size: 17),
                    tooltip: 'Copy',
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    onPressed: () =>
                        MkClipboard.copy(context, value, field.label),
                  ),
                if (widget.trailing != null) widget.trailing!,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The live OTP row of the detail panel: current code, a countdown ring
/// for the seconds left in the period, and a one tap copy button.
class MkOtpRow extends StatefulWidget {
  const MkOtpRow({super.key, required this.entry});

  final KdbxEntry entry;

  @override
  State<MkOtpRow> createState() => _MkOtpRowState();
}

class _MkOtpRowState extends State<MkOtpRow> {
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
  Widget build(BuildContext context) {
    final grouped = _code.length == 6
        ? '${_code.substring(0, 3)} ${_code.substring(3)}'
        : _code;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 7, 4, 9),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: MkColors.borderSubtle)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.apps, size: 15, color: MkColors.textMuted),
              SizedBox(width: 6),
              Text(
                'OTP / 2FA',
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
              Text(
                _code.isEmpty ? 'Not set' : grouped,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2,
                  color: _code.isEmpty
                      ? MkColors.textMuted
                      : MkColors.textPrimary,
                ),
              ),
              const SizedBox(width: 12),
              if (_code.isNotEmpty) ...[
                CircularPercentIndicator(
                  radius: 12,
                  lineWidth: 3,
                  percent: _period == 0 ? 0 : _secondsLeft / _period,
                  backgroundColor: MkColors.cardBorder,
                  progressColor: MkColors.gold,
                  center: Text(
                    '$_secondsLeft',
                    style: const TextStyle(
                      fontSize: 9,
                      color: MkColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Text(
                  's',
                  style: TextStyle(color: MkColors.textMuted, fontSize: 11),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.copy_outlined, size: 17),
                  tooltip: 'Copy code',
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  onPressed: () => MkClipboard.copy(context, _code, 'OTP code'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
