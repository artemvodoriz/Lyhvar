import 'dart:async';
import 'package:flutter/material.dart';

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
///   - Unlit background segments are visible at 20% opacity.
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

  /// Opacity for the unlit background segments (strictly 20% by default).
  final double backgroundOpacity;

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
    this.backgroundOpacity = 0.20,
  })  : value = null,
        isFixedLayout = false,
        customIntSlots = null,
        customOverflow = null,
        customIsDotActive = null,
        customDecSlot0 = null,
        customDecSlot1 = null;

  /// Factory constructor for a fixed-slot digital VFD display matching "X XXX XXX. XX".
  /// Digits occupy strictly stationary positions, right-aligned, with 20% opacity underlays.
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
    this.backgroundOpacity = 0.20,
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
    this.backgroundOpacity = 0.20,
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
      color: color.withOpacity(backgroundOpacity),
    );

    final foregroundStyle = baseStyle.copyWith(
      color: color,
      shadows: enableGlow
          ? [
              Shadow(
                color: color.withOpacity(0.35),
                blurRadius: fontSize * 0.12,
              ),
            ]
          : null,
    );

    if (isFixedLayout) {
      final List<String?> intSlots = customIntSlots ?? parseFixedSlots(value).intSlots;
      final List<String> overflow = customOverflow ?? parseFixedSlots(value).overflow;
      final bool dotActive = customIsDotActive ?? parseFixedSlots(value).isDotActive;
      final String? dec0 = customIntSlots != null ? customDecSlot0 : parseFixedSlots(value).decSlot0;
      final String? dec1 = customIntSlots != null ? customDecSlot1 : parseFixedSlots(value).decSlot1;
      final String label = customIntSlots != null ? 'VFD' : parseFixedSlots(value).semanticLabel;

      Widget buildDigitCell(String? char) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Text('~', style: backgroundStyle),
            if (char != null && char != ' ')
              Text(char, style: foregroundStyle),
          ],
        );
      }

      Widget buildDotCell(bool active) {
        return Stack(
          alignment: Alignment.center,
          children: [
            Text('.', style: backgroundStyle),
            if (active)
              Text('.', style: foregroundStyle),
          ],
        );
      }

      return Semantics(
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
                buildDigitCell(char),

              // Millions (Slot 0)
              buildDigitCell(intSlots[0]),
              Text(' ', style: baseStyle),

              // Thousands (Slots 1, 2, 3)
              buildDigitCell(intSlots[1]),
              buildDigitCell(intSlots[2]),
              buildDigitCell(intSlots[3]),
              Text(' ', style: baseStyle),

              // Units (Slots 4, 5, 6)
              buildDigitCell(intSlots[4]),
              buildDigitCell(intSlots[5]),
              buildDigitCell(intSlots[6]),

              // Dot (Slot 7)
              buildDotCell(dotActive),
              Text(' ', style: baseStyle),

              // Decimals (Slots 8, 9)
              buildDigitCell(dec0),
              buildDigitCell(dec1),
            ],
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

    return Semantics(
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
          Text(
            foreground,
            key: const ValueKey('vfd_foreground'),
            style: foregroundStyle,
            textAlign: TextAlign.left,
          ),
        ],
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
  final bool rollOnChange;
  final VoidCallback? onRollComplete;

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
    this.backgroundOpacity = 0.20,
    this.rollOnChange = true,
    this.onRollComplete,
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
  }

  @override
  void didUpdateWidget(covariant RollingVfdDisplay oldWidget) {
    super.didUpdateWidget(oldWidget);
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

    _timer = Timer.periodic(const Duration(milliseconds: 22), (timer) {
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

      if (!anyChanged) {
        timer.cancel();
        _timer = null;
        widget.onRollComplete?.call();
      }
    });
  }

  void _startRollDown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 22), (timer) {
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

      if (!anyChanged) {
        timer.cancel();
        _timer = null;
        widget.onRollComplete?.call();
      }
    });
  }

  void _startRollUp(dynamic targetVal) {
    _timer?.cancel();
    final target = VfdDisplay.parseFixedSlots(targetVal);

    setState(() {
      _isDotActive = target.isDotActive;
      for (int i = 0; i < 7; i++) {
        if (target.intSlots[i] != null && int.tryParse(target.intSlots[i]!) != null) {
          _intSlots[i] = '0';
        } else {
          _intSlots[i] = target.intSlots[i];
        }
      }
      _decSlot0 = target.decSlot0 != null ? '0' : null;
      _decSlot1 = target.decSlot1 != null ? '0' : null;
    });

    _timer = Timer.periodic(const Duration(milliseconds: 22), (timer) {
      bool anyChanged = false;

      setState(() {
        for (int i = 0; i < 7; i++) {
          final tgt = target.intSlots[i];
          final cur = _intSlots[i];
          if (tgt != null && cur != null) {
            final tDigit = int.tryParse(tgt);
            final cDigit = int.tryParse(cur);
            if (tDigit != null && cDigit != null && cDigit < tDigit) {
              _intSlots[i] = (cDigit + 1).toString();
              anyChanged = true;
            }
          }
        }

        if (target.decSlot0 != null && _decSlot0 != null) {
          final t = int.tryParse(target.decSlot0!);
          final c = int.tryParse(_decSlot0!);
          if (t != null && c != null && c < t) {
            _decSlot0 = (c + 1).toString();
            anyChanged = true;
          }
        }

        if (target.decSlot1 != null && _decSlot1 != null) {
          final t = int.tryParse(target.decSlot1!);
          final c = int.tryParse(_decSlot1!);
          if (t != null && c != null && c < t) {
            _decSlot1 = (c + 1).toString();
            anyChanged = true;
          }
        }
      });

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
    );
  }
}

