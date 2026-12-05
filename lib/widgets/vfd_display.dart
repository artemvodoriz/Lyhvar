import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'vfd_frame_painter.dart';

export 'vfd_frame_painter.dart';

/// A widget that renders numbers in the style of a Vacuum Fluorescent Display (VFD)
/// or 14-segment LCD using the DSEG14 font.
///
/// Features:
/// - Replaces '€' with 'E' for segment display compatibility.
/// - In [VfdDisplay.fixed] mode:
///   - Formats strictly as `X XXX XXX. XX` (no trailing currency symbol).
///   - Uses cell-based stacking where each digit's active character is rendered
///     in the exact same widget stack as its unlit '~' underlay.
///   - Digits NEVER shift, jump, or misalign from their corresponding underlays.
///   - Unlit background segments are visible at 10% opacity with subtle diffusion.
class VfdDisplay extends StatelessWidget {
  /// Default fixed template matching "X XXX XXX. XX"
  static const String defaultFixedTemplate = '~ ~~~ ~~~. ~~';

  /// Raw text for generic / legacy mode
  final String text;

  /// Dynamic value for fixed mode ([double], [int], or [String])
  final dynamic value;

  /// Whether this instance uses the fixed-slot digital layout (X XXX XXX. XX)
  final bool isFixedLayout;

  /// Optional fixed template for the unlit background layer (legacy mode).
  final String? backgroundTemplate;

  /// Font size for the 14-segment characters.
  final double fontSize;

  /// Color of the illuminated segments.
  final Color color;

  /// Font weight (defaults to [FontWeight.normal]).
  final FontWeight fontWeight;

  /// Letter spacing between segment positions.
  final double letterSpacing;

  /// Alignment within the display stack.
  final AlignmentGeometry alignment;

  /// Optional custom font family override (defaults to 'DSEG14').
  final String fontFamily;

  /// Whether to add a subtle ambient phosphor glow shadow to the lit segments.
  final bool enableGlow;

  /// Opacity for the unlit background segments (subtly 10% by default).
  final double backgroundOpacity;

  /// Whether to simulate subtle analog vacuum tube cathode flicker.
  final bool enableFlicker;

  /// Which slot group should blink during amount entry ([VfdInputBlinkTarget.none] by default).
  final VfdInputBlinkTarget inputBlinkTarget;

  /// Optional external animation to synchronize input blinking with [VfdInnerFramePainter].
  final Animation<double>? inputBlinkAnimation;

  final List<String?>? customIntSlots;
  final List<String>? customOverflow;
  final bool? customIsDotActive;
  final String? customDecSlot0;
  final String? customDecSlot1;

  const VfdDisplay({
    super.key,
    required this.text,
    this.backgroundTemplate,
    required this.fontSize,
    required this.color,
    this.fontWeight = FontWeight.normal,
    this.letterSpacing = 1.0,
    this.alignment = Alignment.centerLeft,
    this.fontFamily = 'DSEG14',
    this.enableGlow = true,
    this.backgroundOpacity = 0.10,
    this.enableFlicker = true,
    this.inputBlinkTarget = VfdInputBlinkTarget.none,
    this.inputBlinkAnimation,
  })  : value = null,
        isFixedLayout = false,
        customIntSlots = null,
        customOverflow = null,
        customIsDotActive = null,
        customDecSlot0 = null,
        customDecSlot1 = null;

  /// Factory constructor for a fixed-slot digital VFD display matching "X XXX XXX. XX".
  /// Digits occupy strictly stationary positions, right-aligned, with 10% opacity underlays.
  VfdDisplay.fixed({
    super.key,
    required this.value,
    String currency = 'EUR',
    bool padDecimals = true,
    required this.fontSize,
    required this.color,
    this.fontWeight = FontWeight.normal,
    this.letterSpacing = 1.0,
    this.alignment = Alignment.center,
    this.fontFamily = 'DSEG14',
    this.enableGlow = true,
    this.backgroundOpacity = 0.10,
    this.enableFlicker = true,
    this.inputBlinkTarget = VfdInputBlinkTarget.none,
    this.inputBlinkAnimation,
    this.backgroundTemplate = defaultFixedTemplate,
  })  : isFixedLayout = true,
        customIntSlots = null,
        customOverflow = null,
        customIsDotActive = null,
        customDecSlot0 = null,
        customDecSlot1 = null,
        text = formatFixedSlot(value, padDecimals: padDecimals);

  /// Constructor for cell-driven display (used by animated displays).
  const VfdDisplay.cells({
    super.key,
    required List<String?> intSlots,
    List<String> overflow = const [],
    required bool isDotActive,
    String? decSlot0,
    String? decSlot1,
    required this.fontSize,
    required this.color,
    this.fontWeight = FontWeight.normal,
    this.letterSpacing = 1.0,
    this.alignment = Alignment.center,
    this.fontFamily = 'DSEG14',
    this.enableGlow = true,
    this.backgroundOpacity = 0.10,
    this.enableFlicker = true,
    this.inputBlinkTarget = VfdInputBlinkTarget.none,
    this.inputBlinkAnimation,
  })  : value = null,
        text = '',
        isFixedLayout = true,
        backgroundTemplate = null,
        customIntSlots = intSlots,
        customOverflow = overflow,
        customIsDotActive = isDotActive,
        customDecSlot0 = decSlot0,
        customDecSlot1 = decSlot1;

  /// Converts input text for the foreground layer:
  /// - Maps Euro symbol '€' (U+20AC) to 'E' (U+0045).
  static String formatForeground(String input) {
    return input.replaceAll('€', 'E');
  }

  /// Generates the matching background underlay string:
  /// - Spaces (' ') and colons (':') retain their widths.
  /// - Decimal periods ('.') stay as '.' (zero advance width in DSEG14).
  /// - Any other character (digit, letter, sign, '$', 'E', '~') becomes '~' (all 14 segments on).
  static String formatBackground(String formattedForeground) {
    final buffer = StringBuffer();
    for (int i = 0; i < formattedForeground.length; i++) {
      final char = formattedForeground[i];
      if (char == ' ') {
        buffer.write(' ');
      } else if (char == '.') {
        buffer.write('.');
      } else if (char == ':') {
        buffer.write(':');
      } else {
        buffer.write('~');
      }
    }
    return buffer.toString();
  }

  /// Parses a value into 7 integer slots (millions, thousands group, units group)
  /// and 2 decimal slots for pixel-perfect cell-based alignment.
  static ({
    List<String?> intSlots,
    List<String> overflow,
    bool isDotActive,
    String? decSlot0,
    String? decSlot1,
    String semanticLabel,
  }) parseFixedSlots(dynamic value) {
    bool isNegative = false;
    String raw = '';

    if (value == null) {
      raw = '';
    } else if (value is num) {
      if (value < 0) {
        isNegative = true;
        raw = value.abs().toStringAsFixed(2);
      } else {
        raw = value.toStringAsFixed(2);
      }
    } else {
      raw = value.toString().trim();
      raw = raw.replaceAll('€', '').replaceAll('\$', '').replaceAll('E', '').replaceAll('₴', '').trim();
      if (raw.startsWith('-')) {
        isNegative = true;
        raw = raw.substring(1).trim();
      } else if (raw.startsWith('+')) {
        raw = raw.substring(1).trim();
      }
    }

    if (raw.isEmpty) {
      return (
        intSlots: [null, null, null, null, null, null, '0'],
        overflow: <String>[],
        isDotActive: true,
        decSlot0: '0',
        decSlot1: '0',
        semanticLabel: '0.00',
      );
    }

    final hasDot = raw.contains('.');
    final parts = raw.split('.');
    String intDigits = parts[0].replaceAll(' ', '');
    if (intDigits.isEmpty) intDigits = '0';

    final List<String> activeIntChars = [];
    if (isNegative) {
      activeIntChars.add('-');
    }
    for (int i = 0; i < intDigits.length; i++) {
      activeIntChars.add(intDigits[i]);
    }

    final List<String?> intSlots = List.filled(7, null);
    final List<String> overflow = [];

    if (activeIntChars.length <= 7) {
      final offset = 7 - activeIntChars.length;
      for (int i = 0; i < activeIntChars.length; i++) {
        intSlots[offset + i] = activeIntChars[i];
      }
    } else {
      final overflowCount = activeIntChars.length - 7;
      overflow.addAll(activeIntChars.sublist(0, overflowCount));
      for (int i = 0; i < 7; i++) {
        intSlots[i] = activeIntChars[overflowCount + i];
      }
    }

    String? dec0;
    String? dec1;
    bool dotActive = true;

    if (hasDot) {
      final decPart = parts.length > 1 ? parts[1].replaceAll(' ', '') : '';
      if (decPart.isEmpty) {
        dec0 = null;
        dec1 = null;
      } else if (decPart.length == 1) {
        dec0 = decPart[0];
        dec1 = null;
      } else {
        dec0 = decPart[0];
        dec1 = decPart[1];
      }
    } else {
      dec0 = '0';
      dec1 = '0';
    }

    final label = '${isNegative ? '-' : ''}$intDigits.${dec0 ?? '0'}${dec1 ?? '0'}';

    return (
      intSlots: intSlots,
      overflow: overflow,
      isDotActive: dotActive,
      decSlot0: dec0,
      decSlot1: dec1,
      semanticLabel: label,
    );
  }

  /// Formats an amount ([double], [int], or [String]) into `X XXX XXX. XX`
  /// with leading spaces matching the 13-character fixed template `~ ~~~ ~~~. ~~`.
  static String formatFixedSlot(
    dynamic value, {
    String currency = 'EUR',
    bool padDecimals = true,
  }) {
    final parsed = parseFixedSlots(value);

    final buffer = StringBuffer();

    // Millions
    buffer.write(parsed.intSlots[0] ?? ' ');
    buffer.write(' ');

    // Thousands
    buffer.write(parsed.intSlots[1] ?? ' ');
    buffer.write(parsed.intSlots[2] ?? ' ');
    buffer.write(parsed.intSlots[3] ?? ' ');
    buffer.write(' ');

    // Units
    buffer.write(parsed.intSlots[4] ?? ' ');
    buffer.write(parsed.intSlots[5] ?? ' ');
    buffer.write(parsed.intSlots[6] ?? ' ');

    // Dot + space
    buffer.write(parsed.isDotActive ? '.' : ' ');
    buffer.write(' ');

    // Decimals
    buffer.write(parsed.decSlot0 ?? ' ');
    buffer.write(parsed.decSlot1 ?? ' ');

    return buffer.toString();
  }

  /// Generates layered phosphor bloom shadows resembling physical vacuum tube emissions.
  /// Uses 3 tuned passes for crisp legibility and low GPU overhead on mobile devices.
  static List<Shadow> createPhosphorGlow(Color color, double fontSize) {
    final coreWhiteHot = Color.lerp(color, Colors.white, 0.40) ?? color;
    return [
      // Hot incandescent filament / phosphor core
      Shadow(
        color: coreWhiteHot.withValues(alpha: 0.90),
        blurRadius: fontSize * 0.03,
      ),
      // Saturated inner phosphor bloom
      Shadow(
        color: color.withValues(alpha: 0.50),
        blurRadius: fontSize * 0.16,
      ),
      // Soft ambient phosphor halo
      Shadow(
        color: color.withValues(alpha: 0.22),
        blurRadius: fontSize * 0.52,
      ),
    ];
  }

  /// Generates restrained phosphor bloom shadows for secondary/subline indicator labels and icons.
  static List<Shadow> createSublineGlow(Color color) {
    final core = Color.lerp(color, Colors.white, 0.25) ?? color;
    return [
      Shadow(color: core.withValues(alpha: 0.60), blurRadius: 1.0),
      Shadow(color: color.withValues(alpha: 0.20), blurRadius: 2.5),
      Shadow(color: color.withValues(alpha: 0.06), blurRadius: 5.0),
    ];
  }

  /// Generates layered phosphor bloom shadows tailored for interactive button icons and labels.
  static List<Shadow> createButtonGlow(Color color, [double size = 22.0]) {
    final coreWhiteHot = Color.lerp(color, Colors.white, 0.40) ?? color;
    return [
      Shadow(
        color: coreWhiteHot.withValues(alpha: 0.65),
        blurRadius: math.max(1.2, size * 0.06),
      ),
      Shadow(
        color: color.withValues(alpha: 0.40),
        blurRadius: math.max(5.0, size * 0.26),
      ),
      Shadow(
        color: color.withValues(alpha: 0.18),
        blurRadius: math.max(16.0, size * 0.85),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: 1.0,
    );

    final backgroundStyle = baseStyle.copyWith(
      color: color.withValues(alpha: backgroundOpacity),
      shadows: [
        Shadow(
          color: color.withValues(alpha: backgroundOpacity * 0.45),
          blurRadius: 1.2,
        ),
      ],
    );

    final foregroundStyle = baseStyle.copyWith(
      color: color,
      shadows: enableGlow ? createPhosphorGlow(color, fontSize) : null,
    );

    if (isFixedLayout) {
      final parsed = customIntSlots == null ? parseFixedSlots(value) : null;
      final List<String?> intSlots = customIntSlots ?? parsed!.intSlots;
      final List<String> overflow = customOverflow ?? parsed!.overflow;
      final bool dotActive = customIsDotActive ?? parsed!.isDotActive;
      final String? dec0 = customIntSlots != null ? customDecSlot0 : parsed!.decSlot0;
      final String? dec1 = customIntSlots != null ? customDecSlot1 : parsed!.decSlot1;
      final String label = customIntSlots != null ? 'VFD' : parsed!.semanticLabel;

      Widget buildDigitCell(String? char, {bool isInputBlinking = false}) {
        Widget? activeChild;
        if (char != null && char != ' ') {
          activeChild = VfdTubeFlicker(
            enabled: enableFlicker,
            child: Text(char, style: foregroundStyle),
          );
          if (isInputBlinking) {
            activeChild = VfdInputBlinkCell(
              active: true,
              child: activeChild,
            );
          }
        }
        return Stack(
          alignment: Alignment.center,
          children: [
            Text('~', style: backgroundStyle),
            if (activeChild != null) activeChild,
          ],
        );
      }

      Widget buildDotCell(bool active) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Text('.', style: backgroundStyle),
            if (active)
              VfdTubeFlicker(
                enabled: enableFlicker,
                child: Text('.', style: foregroundStyle),
              ),
          ],
        );
      }

      final isUnitsBlinking = inputBlinkTarget == VfdInputBlinkTarget.units;
      final isCentsBlinking = inputBlinkTarget == VfdInputBlinkTarget.cents;
      final displayDec0 = (isCentsBlinking && (dec0 == null || dec0 == ' ')) ? '0' : dec0;
      final displayDec1 = (isCentsBlinking && (dec1 == null || dec1 == ' ')) ? '0' : dec1;

      return VfdFlickerHost(
        enabled: enableFlicker,
        child: VfdInputBlinkHost(
          enabled: inputBlinkTarget != VfdInputBlinkTarget.none,
          externalAnimation: inputBlinkAnimation,
          child: Semantics(
            label: label,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: alignment,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Overflow cells (if number has >= 8 digits)
                  for (final char in overflow)
                    buildDigitCell(char, isInputBlinking: isUnitsBlinking),

                  // Millions (Slot 0)
                  buildDigitCell(intSlots[0], isInputBlinking: isUnitsBlinking),
                  Text(' ', style: baseStyle),

                  // Thousands (Slots 1, 2, 3)
                  buildDigitCell(intSlots[1], isInputBlinking: isUnitsBlinking),
                  buildDigitCell(intSlots[2], isInputBlinking: isUnitsBlinking),
                  buildDigitCell(intSlots[3], isInputBlinking: isUnitsBlinking),
                  Text(' ', style: baseStyle),

                  // Units (Slots 4, 5, 6)
                  buildDigitCell(intSlots[4], isInputBlinking: isUnitsBlinking),
                  buildDigitCell(intSlots[5], isInputBlinking: isUnitsBlinking),
                  buildDigitCell(intSlots[6], isInputBlinking: isUnitsBlinking),

                  // Dot (Slot 7)
                  buildDotCell(dotActive),
                  Text(' ', style: baseStyle),

                  // Decimals (Slots 8, 9)
                  buildDigitCell(displayDec0, isInputBlinking: isCentsBlinking),
                  buildDigitCell(displayDec1, isInputBlinking: isCentsBlinking),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Generic / Legacy Stack mode
    final foreground = formatForeground(text);
    final String bgSource = backgroundTemplate ?? foreground;
    final String adjustedBgSource;
    if (bgSource.length < foreground.length) {
      adjustedBgSource = '~' * (foreground.length - bgSource.length) + bgSource;
    } else {
      adjustedBgSource = bgSource;
    }
    final background = formatBackground(formatForeground(adjustedBgSource));

    return VfdFlickerHost(
      enabled: enableFlicker,
      child: Semantics(
        label: text.trim(),
        child: Stack(
          alignment: alignment,
          children: [
            Text(
              background,
              key: const ValueKey('vfd_background'),
              style: backgroundStyle,
              textAlign: TextAlign.left,
            ),
            VfdTubeFlicker(
              enabled: enableFlicker,
              child: Text(
                foreground,
                key: const ValueKey('vfd_foreground'),
                style: foregroundStyle,
                textAlign: TextAlign.left,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// An animated VFD display that simulates analog mechanical odometer / countdown rolls.
///
/// When transitioning from a non-zero number to empty/zero, digits rapidly count down
/// (e.g. 5->4->3->2->1->0->unlit) in a snappy analog style (~22ms per step).
/// When transitioning to a non-zero number, digits can rapidly roll up (0->1->2...->target).
class RollingVfdDisplay extends StatefulWidget {
  final dynamic value;
  final double fontSize;
  final Color color;
  final FontWeight fontWeight;
  final double letterSpacing;
  final AlignmentGeometry alignment;
  final String fontFamily;
  final bool enableGlow;
  final double backgroundOpacity;
  final bool enableFlicker;
  final VfdInputBlinkTarget inputBlinkTarget;
  final Animation<double>? inputBlinkAnimation;
  final Duration rollStepDuration;
  final bool rollOnChange;
  final VoidCallback? onRollComplete;

  /// Optional notifier that receives updated slots data on every roll transition tick.
  final ValueNotifier<VfdSlotsData>? slotsNotifier;

  /// Optional callback invoked whenever slots data changes.
  final void Function(VfdSlotsData slots)? onSlotsChanged;

  const RollingVfdDisplay({
    super.key,
    required this.value,
    this.fontSize = 72,
    required this.color,
    this.fontWeight = FontWeight.normal,
    this.letterSpacing = 2.0,
    this.alignment = Alignment.center,
    this.fontFamily = 'DSEG14',
    this.enableGlow = true,
    this.backgroundOpacity = 0.10,
    this.enableFlicker = true,
    this.inputBlinkTarget = VfdInputBlinkTarget.none,
    this.inputBlinkAnimation,
    this.rollStepDuration = const Duration(milliseconds: 44),
    this.rollOnChange = true,
    this.onRollComplete,
    this.slotsNotifier,
    this.onSlotsChanged,
  });

  @override
  State<RollingVfdDisplay> createState() => RollingVfdDisplayState();
}

class RollingVfdDisplayState extends State<RollingVfdDisplay> {
  List<String?> _intSlots = List.filled(7, null);
  final List<String> _overflow = [];
  String? _decSlot0;
  String? _decSlot1;
  bool _isDotActive = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _setSlotsFromValue(widget.value);
  }

  void _setSlotsFromValue(dynamic val) {
    if (val == null || val.toString().trim().isEmpty) {
      _intSlots = List.filled(7, null);
      _overflow.clear();
      _decSlot0 = null;
      _decSlot1 = null;
      _isDotActive = false;
    } else {
      final parsed = VfdDisplay.parseFixedSlots(val);
      _intSlots = List.from(parsed.intSlots);
      _overflow.clear();
      _overflow.addAll(parsed.overflow);
      _decSlot0 = parsed.decSlot0;
      _decSlot1 = parsed.decSlot1;
      _isDotActive = parsed.isDotActive;
    }
    _notifySlots();
  }

  void _notifySlots() {
    final data = VfdSlotsData(
      intSlots: List.unmodifiable(_intSlots),
      overflow: List.unmodifiable(_overflow),
      isDotActive: _isDotActive,
      decSlot0: _decSlot0,
      decSlot1: _decSlot1,
    );
    widget.slotsNotifier?.value = data;
    widget.onSlotsChanged?.call(data);
  }

  @override
  void didUpdateWidget(covariant RollingVfdDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.slotsNotifier != oldWidget.slotsNotifier) {
      _notifySlots();
    }
    if (oldWidget.value != widget.value) {
      if (widget.rollOnChange) {
        _startRollTransition(widget.value);
      } else {
        _timer?.cancel();
        setState(() {
          _setSlotsFromValue(widget.value);
        });
      }
    }
  }

  /// Manually triggers an analog roll-down to blank.
  void rollDownToBlank() {
    _startRollDown();
  }

  /// Manually triggers an analog roll-up to a target value.
  void rollUpToValue(dynamic targetValue) {
    _startRollTransition(targetValue);
  }

  void _startRollTransition(dynamic targetVal) {
    _timer?.cancel();

    final isTargetBlank = targetVal == null || targetVal.toString().trim().isEmpty;

    if (isTargetBlank) {
      // Roll-down countdown: 5->4->3->2->1->0->blank!
      _startRollDown();
      return;
    }

    final target = VfdDisplay.parseFixedSlots(targetVal);

    // Check if current display is completely blank
    bool currentlyAllBlank = true;
    for (final s in _intSlots) {
      if (s != null) {
        currentlyAllBlank = false;
        break;
      }
    }
    if (_decSlot0 != null || _decSlot1 != null) currentlyAllBlank = false;

    // If starting from blank, initialize slots to start rolling where target has a digit
    if (currentlyAllBlank) {
      setState(() {
        _isDotActive = target.isDotActive;
        for (int i = 0; i < 7; i++) {
          final t = target.intSlots[i];
          if (t != null) {
            final tDigit = int.tryParse(t);
            if (tDigit != null) {
              _intSlots[i] = tDigit == 0 ? '4' : '0';
            } else {
              _intSlots[i] = t; // e.g. '-'
            }
          } else {
            _intSlots[i] = null;
          }
        }
        _overflow.clear();
        _overflow.addAll(target.overflow);
        _decSlot0 = target.decSlot0 != null ? (target.decSlot0 == '0' ? '4' : '0') : null;
        _decSlot1 = target.decSlot1 != null ? (target.decSlot1 == '0' ? '4' : '0') : null;
      });
    }

    _timer = Timer.periodic(widget.rollStepDuration, (timer) {
      bool anyChanged = false;

      setState(() {
        _isDotActive = target.isDotActive;
        _overflow.clear();
        _overflow.addAll(target.overflow);

        // Transition integer slots
        for (int i = 0; i < 7; i++) {
          final tgt = target.intSlots[i];
          final cur = _intSlots[i];

          if (tgt == cur) continue;

          if (tgt == null) {
            if (cur != null) {
              final c = int.tryParse(cur);
              if (c != null && c > 0) {
                _intSlots[i] = (c - 1).toString();
                anyChanged = true;
              } else {
                _intSlots[i] = null;
                anyChanged = true;
              }
            }
          } else if (cur == null) {
            final t = int.tryParse(tgt);
            if (t != null) {
              _intSlots[i] = t == 0 ? '4' : '0';
              anyChanged = true;
            } else {
              _intSlots[i] = tgt;
              anyChanged = true;
            }
          } else {
            final t = int.tryParse(tgt);
            final c = int.tryParse(cur);
            if (t != null && c != null) {
              if (c < t) {
                _intSlots[i] = (c + 1).toString();
                anyChanged = true;
              } else if (c > t) {
                _intSlots[i] = (c - 1).toString();
                anyChanged = true;
              }
            } else {
              _intSlots[i] = tgt;
              anyChanged = true;
            }
          }
        }

        // Transition decSlot0
        final tgt0 = target.decSlot0;
        final cur0 = _decSlot0;
        if (tgt0 != cur0) {
          if (tgt0 == null) {
            if (cur0 != null) {
              final c = int.tryParse(cur0);
              if (c != null && c > 0) {
                _decSlot0 = (c - 1).toString();
                anyChanged = true;
              } else {
                _decSlot0 = null;
                anyChanged = true;
              }
            }
          } else if (cur0 == null) {
            final t = int.tryParse(tgt0);
            if (t != null) {
              _decSlot0 = t == 0 ? '4' : '0';
              anyChanged = true;
            } else {
              _decSlot0 = tgt0;
              anyChanged = true;
            }
          } else {
            final t = int.tryParse(tgt0);
            final c = int.tryParse(cur0);
            if (t != null && c != null) {
              if (c < t) {
                _decSlot0 = (c + 1).toString();
                anyChanged = true;
              } else if (c > t) {
                _decSlot0 = (c - 1).toString();
                anyChanged = true;
              }
            } else {
              _decSlot0 = tgt0;
              anyChanged = true;
            }
          }
        }

        // Transition decSlot1
        final tgt1 = target.decSlot1;
        final cur1 = _decSlot1;
        if (tgt1 != cur1) {
          if (tgt1 == null) {
            if (cur1 != null) {
              final c = int.tryParse(cur1);
              if (c != null && c > 0) {
                _decSlot1 = (c - 1).toString();
                anyChanged = true;
              } else {
                _decSlot1 = null;
                anyChanged = true;
              }
            }
          } else if (cur1 == null) {
            final t = int.tryParse(tgt1);
            if (t != null) {
              _decSlot1 = t == 0 ? '4' : '0';
              anyChanged = true;
            } else {
              _decSlot1 = tgt1;
              anyChanged = true;
            }
          } else {
            final t = int.tryParse(tgt1);
            final c = int.tryParse(cur1);
            if (t != null && c != null) {
              if (c < t) {
                _decSlot1 = (c + 1).toString();
                anyChanged = true;
              } else if (c > t) {
                _decSlot1 = (c - 1).toString();
                anyChanged = true;
              }
            } else {
              _decSlot1 = tgt1;
              anyChanged = true;
            }
          }
        }
      });

      _notifySlots();

      if (!anyChanged) {
        timer.cancel();
        _timer = null;
        widget.onRollComplete?.call();
      }
    });
  }

  void _startRollDown() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.rollStepDuration, (timer) {
      bool anyChanged = false;
      bool hasActiveDigit = false;

      setState(() {
        for (int i = 0; i < _intSlots.length; i++) {
          final s = _intSlots[i];
          if (s != null) {
            final digit = int.tryParse(s);
            if (digit != null) {
              if (digit > 0) {
                _intSlots[i] = (digit - 1).toString();
                anyChanged = true;
                hasActiveDigit = true;
              } else {
                _intSlots[i] = null; // 0 extinguished
                anyChanged = true;
              }
            } else {
              _intSlots[i] = null;
              anyChanged = true;
            }
          }
        }

        if (_decSlot0 != null) {
          final d = int.tryParse(_decSlot0!);
          if (d != null && d > 0) {
            _decSlot0 = (d - 1).toString();
            anyChanged = true;
            hasActiveDigit = true;
          } else {
            _decSlot0 = null;
            anyChanged = true;
          }
        }

        if (_decSlot1 != null) {
          final d = int.tryParse(_decSlot1!);
          if (d != null && d > 0) {
            _decSlot1 = (d - 1).toString();
            anyChanged = true;
            hasActiveDigit = true;
          } else {
            _decSlot1 = null;
            anyChanged = true;
          }
        }

        if (!hasActiveDigit && _decSlot0 == null && _decSlot1 == null) {
          _isDotActive = false;
        }
      });

      _notifySlots();

      if (!anyChanged) {
        timer.cancel();
        _timer = null;
        widget.onRollComplete?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return VfdDisplay.cells(
      intSlots: _intSlots,
      overflow: _overflow,
      isDotActive: _isDotActive,
      decSlot0: _decSlot0,
      decSlot1: _decSlot1,
      fontSize: widget.fontSize,
      color: widget.color,
      fontWeight: widget.fontWeight,
      letterSpacing: widget.letterSpacing,
      alignment: widget.alignment,
      fontFamily: widget.fontFamily,
      enableGlow: widget.enableGlow,
      backgroundOpacity: widget.backgroundOpacity,
      enableFlicker: widget.enableFlicker,
      inputBlinkTarget: widget.inputBlinkTarget,
      inputBlinkAnimation: widget.inputBlinkAnimation,
    );
  }
}

/// Provides a single shared flicker [Animation<double>] to descendant [VfdTubeFlicker]
/// widgets so an entire VFD display shares one ticker instead of creating one per digit.
class VfdFlickerHost extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const VfdFlickerHost({
    super.key,
    required this.child,
    this.enabled = true,
  });

  @override
  State<VfdFlickerHost> createState() => _VfdFlickerHostState();
}

class _VfdFlickerHostState extends State<VfdFlickerHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacityAnimation;

  static bool get _isTestEnv =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _opacityAnimation = Tween<double>(begin: 0.91, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    if (widget.enabled && !_isTestEnv) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant VfdFlickerHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled != oldWidget.enabled) {
      if (widget.enabled && !_isTestEnv) {
        if (!_controller.isAnimating) _controller.repeat(reverse: true);
      } else {
        _controller.stop();
        _controller.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || _isTestEnv) {
      return widget.child;
    }
    return _VfdFlickerScope(
      opacityAnimation: _opacityAnimation,
      child: widget.child,
    );
  }
}

class _VfdFlickerScope extends InheritedWidget {
  final Animation<double> opacityAnimation;

  const _VfdFlickerScope({
    required this.opacityAnimation,
    required super.child,
  });

  static Animation<double>? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_VfdFlickerScope>()?.opacityAnimation;
  }

  @override
  bool updateShouldNotify(covariant _VfdFlickerScope oldWidget) {
    return opacityAnimation != oldWidget.opacityAnimation;
  }
}

/// A widget that applies a subtle, organic analog flicker to vacuum tube elements.
/// Shares the ancestor [VfdFlickerHost] animation when available and uses
/// [FadeTransition] so no per-frame widget rebuilds or extra [Opacity] layers occur.
class VfdTubeFlicker extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const VfdTubeFlicker({
    super.key,
    required this.child,
    this.enabled = true,
  });

  @override
  State<VfdTubeFlicker> createState() => _VfdTubeFlickerState();
}

class _VfdTubeFlickerState extends State<VfdTubeFlicker>
    with SingleTickerProviderStateMixin {
  AnimationController? _localController;
  Animation<double>? _localOpacity;

  static bool get _isTestEnv =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  void _ensureLocalController() {
    if (_localController != null) return;
    _localController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _localOpacity = Tween<double>(begin: 0.91, end: 1.0).animate(
      CurvedAnimation(parent: _localController!, curve: Curves.easeInOut),
    );
    if (widget.enabled && !_isTestEnv) {
      _localController!.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant VfdTubeFlicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_localController != null && widget.enabled != oldWidget.enabled) {
      if (widget.enabled && !_isTestEnv) {
        if (!_localController!.isAnimating) _localController!.repeat(reverse: true);
      } else {
        _localController!.stop();
        _localController!.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _localController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || _isTestEnv) {
      return widget.child;
    }

    final sharedOpacity = _VfdFlickerScope.maybeOf(context);
    if (sharedOpacity != null) {
      return FadeTransition(
        opacity: sharedOpacity,
        child: widget.child,
      );
    }

    _ensureLocalController();
    return FadeTransition(
      opacity: _localOpacity!,
      child: widget.child,
    );
  }
}

/// Provides a single shared phosphor-decay blink [Animation<double>] to
/// active input digit cells ([VfdInputBlinkCell]).
///
/// The curve mimics real vacuum fluorescent tube persistence:
/// steady full brightness -> quick turn-off leaving a faint phosphor afterglow
/// -> smooth exponential-like decay down to ultra-light glow -> smooth re-ignition.
class VfdInputBlinkHost extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final Animation<double>? externalAnimation;

  const VfdInputBlinkHost({
    super.key,
    required this.child,
    this.enabled = true,
    this.externalAnimation,
  });

  /// Builds the shared VFD phosphor-decay curve (`1.0` steady -> quick drop to `0.16`
  /// -> smooth decay `0.16 -> 0.03` -> smooth re-ignition `0.03 -> 1.0`).
  static Animation<double> createPhosphorBlinkAnimation(AnimationController controller) {
    return TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 52,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.16)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 8,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.16, end: 0.03)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 34,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.03, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 6,
      ),
    ]).animate(controller);
  }

  @override
  State<VfdInputBlinkHost> createState() => _VfdInputBlinkHostState();
}

class _VfdInputBlinkHostState extends State<VfdInputBlinkHost>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _blinkOpacity;

  static bool get _isTestEnv =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  void _ensureLocalController() {
    if (_controller != null) return;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _blinkOpacity = VfdInputBlinkHost.createPhosphorBlinkAnimation(_controller!);
    if (widget.enabled && !_isTestEnv) {
      _controller!.repeat();
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.externalAnimation == null) {
      _ensureLocalController();
    }
  }

  @override
  void didUpdateWidget(covariant VfdInputBlinkHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.externalAnimation != null) {
      _controller?.stop();
      return;
    }
    _ensureLocalController();
    if (widget.enabled != oldWidget.enabled || oldWidget.externalAnimation != null) {
      if (widget.enabled && !_isTestEnv) {
        if (!_controller!.isAnimating) {
          _controller!.value = 0.0;
          _controller!.repeat();
        }
      } else {
        _controller!.stop();
        _controller!.value = 0.0;
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || _isTestEnv) {
      return widget.child;
    }
    final animation = widget.externalAnimation ?? _blinkOpacity;
    if (animation == null) return widget.child;
    return _VfdInputBlinkScope(
      opacityAnimation: animation,
      child: widget.child,
    );
  }
}

class _VfdInputBlinkScope extends InheritedWidget {
  final Animation<double> opacityAnimation;

  const _VfdInputBlinkScope({
    required this.opacityAnimation,
    required super.child,
  });

  static Animation<double>? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_VfdInputBlinkScope>()?.opacityAnimation;
  }

  @override
  bool updateShouldNotify(covariant _VfdInputBlinkScope oldWidget) {
    return opacityAnimation != oldWidget.opacityAnimation;
  }
}

/// Applies the shared VFD phosphor-decay blink animation to an active input cell.
class VfdInputBlinkCell extends StatelessWidget {
  final Widget child;
  final bool active;

  const VfdInputBlinkCell({
    super.key,
    required this.child,
    this.active = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!active) return child;
    final sharedOpacity = _VfdInputBlinkScope.maybeOf(context);
    if (sharedOpacity == null) return child;
    return FadeTransition(
      opacity: sharedOpacity,
      child: child,
    );
  }
}


