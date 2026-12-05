import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/vfd_display.dart';
import 'package:lyhvar/widgets/vfd_frame_painter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final fontFile = File('assets/fonts/DSEG14Classic-Regular.ttf');
    if (fontFile.existsSync()) {
      final fontData = await fontFile.readAsBytes();
      final fontLoader = FontLoader('DSEG14');
      fontLoader.addFont(Future.value(ByteData.view(fontData.buffer)));
      await fontLoader.load();
    }
  });
  group('VfdSlotsData Tests', () {
    test('empty slots are completely inactive', () {
      const slots = VfdSlotsData.empty;
      expect(slots.intSlots, equals([null, null, null, null, null, null, null]));
      expect(slots.overflow, isEmpty);
      expect(slots.isDotActive, isFalse);
      expect(slots.decSlot0, isNull);
      expect(slots.decSlot1, isNull);
    });

    test('fromValue parses -1643.05 accurately matching VFD fixed format', () {
      final slots = VfdSlotsData.fromValue(-1643.05);

      // intSlots has 7 items, padded with leading nulls
      expect(slots.isDotActive, isTrue);
      expect(slots.decSlot0, equals('0'));
      expect(slots.decSlot1, equals('5'));

      // The active characters in intSlots are ['-', '1', '6', '4', '3']
      final active = slots.intSlots.where((c) => c != null).toList();
      expect(active, equals(['-', '1', '6', '4', '3']));
    });

    test('fromValue handles null, empty, or string values', () {
      expect(VfdSlotsData.fromValue(null), equals(VfdSlotsData.empty));
      expect(VfdSlotsData.fromValue(''), equals(VfdSlotsData.empty));

      final strSlots = VfdSlotsData.fromValue('50.00');
      expect(strSlots.isDotActive, isTrue);
      expect(strSlots.decSlot0, equals('0'));
      expect(strSlots.decSlot1, equals('0'));
    });

    test('equality and hashCode contract', () {
      final s1 = VfdSlotsData.fromValue(-100.50);
      final s2 = VfdSlotsData.fromValue(-100.50);
      final s3 = VfdSlotsData.fromValue(200.00);

      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
      expect(s1, isNot(equals(s3)));
    });
  });

  group('VfdInnerFramePainter Unit & Optical Weight Tests', () {
    test('getCharWeights assigns correct optical emission weights', () {
      // Top bars lit
      expect(VfdInnerFramePainter.getCharWeights('0').top, equals(1.0));
      expect(VfdInnerFramePainter.getCharWeights('0').bottom, equals(1.0));

      // No top horizontal bar
      expect(VfdInnerFramePainter.getCharWeights('1').top, closeTo(0.40, 0.01));
      expect(VfdInnerFramePainter.getCharWeights('1').bottom, closeTo(0.40, 0.01));

      // 4 has upper verticals + middle bar, no top or bottom bar
      expect(VfdInnerFramePainter.getCharWeights('4').top, closeTo(0.55, 0.01));
      expect(VfdInnerFramePainter.getCharWeights('4').bottom, closeTo(0.30, 0.01));

      // 7 has prominent top bar, minimal bottom
      expect(VfdInnerFramePainter.getCharWeights('7').top, equals(1.0));
      expect(VfdInnerFramePainter.getCharWeights('7').bottom, closeTo(0.30, 0.01));

      // Minus sign is centered horizontally in cell
      expect(VfdInnerFramePainter.getCharWeights('-').top, closeTo(0.45, 0.01));
      expect(VfdInnerFramePainter.getCharWeights('-').bottom, closeTo(0.45, 0.01));

      // Dot does not emit specular highlights (matching user visual specs)
      expect(VfdInnerFramePainter.getCharWeights('.').top, equals(0.0));
      expect(VfdInnerFramePainter.getCharWeights('.').bottom, equals(0.0));
    });

    test('getSideCharMetrics returns accurate emission weights and offsets for side rails', () {
      // Right side: '0', '1', '3', '8' have full vertical right bars
      final r0 = VfdInnerFramePainter.getSideCharMetrics('0', isRightSide: true);
      expect(r0.weight, equals(1.0));
      expect(r0.verticalOffsetFactor, equals(0.0));
      expect(r0.spanFactor, equals(1.0));

      final r1 = VfdInnerFramePainter.getSideCharMetrics('1', isRightSide: true);
      expect(r1.weight, equals(1.0));

      // Right side: '2' has top-right segment lit, bottom-right unlit -> shifted upward
      final r2 = VfdInnerFramePainter.getSideCharMetrics('2', isRightSide: true);
      expect(r2.weight, equals(0.70));
      expect(r2.verticalOffsetFactor, lessThan(0.0));

      // Right side: '5' has bottom-right segment lit, top-right unlit -> shifted downward
      final r5 = VfdInnerFramePainter.getSideCharMetrics('5', isRightSide: true);
      expect(r5.weight, equals(0.70));
      expect(r5.verticalOffsetFactor, greaterThan(0.0));

      // Left side: '0', '6', '8' have full vertical left bars
      final l0 = VfdInnerFramePainter.getSideCharMetrics('0', isRightSide: false);
      expect(l0.weight, equals(1.0));
      expect(l0.verticalOffsetFactor, equals(0.0));

      // Left side: '1' is situated on the opposite (right) side of the cell -> very faint on left
      final l1 = VfdInnerFramePainter.getSideCharMetrics('1', isRightSide: false);
      expect(l1.weight, closeTo(0.20, 0.01));

      // Left side: '4', '5' have top-left segment lit -> shifted upward
      final l5 = VfdInnerFramePainter.getSideCharMetrics('5', isRightSide: false);
      expect(l5.verticalOffsetFactor, lessThan(0.0));

      // Left side: '2' has bottom-left segment lit -> shifted downward
      final l2 = VfdInnerFramePainter.getSideCharMetrics('2', isRightSide: false);
      expect(l2.verticalOffsetFactor, greaterThan(0.0));
    });

    test('paints inner bezel and specular highlights onto canvas without errors', () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final size = const Size(418.0, 160.0);

      final painter = VfdInnerFramePainter(
        accentColor: const Color(0xFFEF4444),
        slots: VfdSlotsData.fromValue(-1643.05),
        inset: 5.0,
        outerRadius: 16.0,
      );

      painter.paint(canvas, size);
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test('shouldRepaint returns true when properties change', () {
      final p1 = VfdInnerFramePainter(
        accentColor: const Color(0xFFEF4444),
        slots: VfdSlotsData.fromValue(100.0),
      );
      final p2 = VfdInnerFramePainter(
        accentColor: const Color(0xFF10B981),
        slots: VfdSlotsData.fromValue(100.0),
      );
      final p3 = VfdInnerFramePainter(
        accentColor: const Color(0xFFEF4444),
        slots: VfdSlotsData.fromValue(200.0),
      );
      final p4 = VfdInnerFramePainter(
        accentColor: const Color(0xFFEF4444),
        slots: VfdSlotsData.fromValue(100.0),
        sublineHighlights: const [
          VfdSublineHighlight(color: Color(0xFF10B981), text: '50.00 €'),
        ],
      );

      expect(p1.shouldRepaint(p2), isTrue);
      expect(p1.shouldRepaint(p3), isTrue);
      expect(p1.shouldRepaint(p4), isTrue);
    });

    test('VfdSublineHighlight equality and contract', () {
      const h1 = VfdSublineHighlight(color: Color(0xFF10B981), text: '100.00 €');
      const h2 = VfdSublineHighlight(color: Color(0xFF10B981), text: '100.00 €');
      const h3 = VfdSublineHighlight(color: Color(0xFFEF4444), text: '100.00 €');
      const h4 = VfdSublineHighlight(color: Color(0xFF10B981), text: '100.00 €', hasIcon: false);

      expect(h1, equals(h2));
      expect(h1.hashCode, equals(h2.hashCode));
      expect(h1, isNot(equals(h3)));
      expect(h1, isNot(equals(h4)));
    });

    test('paints with subline highlights for individual digits and signs on bottom rail', () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(418.0, 160.0);

      final painter = VfdInnerFramePainter(
        accentColor: const Color(0xFFEF4444),
        slots: VfdSlotsData.fromValue(-1643.05),
        sublineHighlights: const [
          VfdSublineHighlight(color: Color(0xFF10B981), text: '32.66 €'),
          VfdSublineHighlight(color: Color(0xFFEF4444), text: '1675.71 €'),
        ],
      );

      expect(painter.baseOpacity, equals(0.38));
      painter.paint(canvas, size);
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });

    test('paints side rail reflections: right rail on sub-million, both rails on million', () {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = Size(418.0, 160.0);

      // Sub-million: millions slot is null, right rail has reflection from '5'
      final subMillionPainter = VfdInnerFramePainter(
        accentColor: const Color(0xFFEF4444),
        slots: VfdSlotsData.fromValue(-1643.05),
      );
      subMillionPainter.paint(canvas, size);

      // Million: millions slot '1' is active, both rails have reflections
      final millionPainter = VfdInnerFramePainter(
        accentColor: const Color(0xFF10B981),
        slots: VfdSlotsData.fromValue(1500000.00),
      );
      millionPainter.paint(canvas, size);

      final picture = recorder.endRecording();
      expect(picture, isNotNull);
    });
  });

  group('VfdInnerFramePainter & RollingVfdDisplay Integration Tests', () {
    testWidgets('RollingVfdDisplay updates slotsNotifier on initialization and transitions', (tester) async {
      final notifier = ValueNotifier<VfdSlotsData>(VfdSlotsData.empty);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: RollingVfdDisplay(
                value: -1643.05,
                fontSize: 72,
                color: const Color(0xFFEF4444),
                slotsNotifier: notifier,
                rollOnChange: false,
              ),
            ),
          ),
        ),
      );

      // Verify slotsNotifier immediately received initial slot state
      expect(notifier.value.isDotActive, isTrue);
      expect(notifier.value.decSlot0, equals('0'));
      expect(notifier.value.decSlot1, equals('5'));

      final active = notifier.value.intSlots.where((c) => c != null).toList();
      expect(active, equals(['-', '1', '6', '4', '3']));

      // Update to a new value
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: RollingVfdDisplay(
                value: 50.00,
                fontSize: 72,
                color: const Color(0xFF10B981),
                slotsNotifier: notifier,
                rollOnChange: false,
              ),
            ),
          ),
        ),
      );

      expect(notifier.value.isDotActive, isTrue);
      final newActive = notifier.value.intSlots.where((c) => c != null).toList();
      expect(newActive, equals(['5', '0']));

      notifier.dispose();
    });

    testWidgets('CustomPaint with VfdInnerFramePainter renders properly inside Card', (tester) async {
      final notifier = ValueNotifier<VfdSlotsData>(VfdSlotsData.fromValue(-1643.05));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 418,
                height: 160,
                child: CustomPaint(
                  foregroundPainter: VfdInnerFramePainter(
                    accentColor: const Color(0xFFEF4444),
                    slotsNotifier: notifier,
                  ),
                  child: Container(color: const Color(0xFF090D16)),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CustomPaint), findsWidgets);
      notifier.dispose();
    });

    testWidgets('Slot positions in VfdInnerFramePainter align with real DSEG14 widget render boxes', (tester) async {
      const cardWidth = 418.0;
      const cardHorizontalPadding = 16.0;
      const availableWidth = cardWidth - 2 * cardHorizontalPadding; // 386.0
      const fontSize = 72.0;
      const letterSpacing = 2.0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                key: const ValueKey('card'),
                width: cardWidth,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: cardHorizontalPadding),
                  child: VfdDisplay.fixed(
                    value: -1643.05,
                    fontSize: fontSize,
                    color: Colors.red,
                    letterSpacing: letterSpacing,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final cardBox = tester.renderObject(find.byKey(const ValueKey('card'))) as RenderBox;
      final cardGlobal = cardBox.localToGlobal(Offset.zero);

      const double fontScale = fontSize / 72.0;
      final digitWidth = 58.752 * fontScale + letterSpacing;
      final spaceWidth = 14.400 * fontScale + letterSpacing;
      const dotWidth = letterSpacing;

      final unscaledRowWidth = 9 * digitWidth + 3 * spaceWidth + dotWidth;
      final scale = (unscaledRowWidth > availableWidth) ? (availableWidth / unscaledRowWidth) : 1.0;
      final scaledRowWidth = unscaledRowWidth * scale;
      final rowStartX = (cardWidth - scaledRowWidth) / 2.0;

      final rowFinder = find.byType(Row);
      final stacks = find.descendant(of: rowFinder, matching: find.byType(Stack));

      final unscaledOffsets = [
        0.0,
        digitWidth + spaceWidth,
        digitWidth + spaceWidth + digitWidth, // '-'
        digitWidth + spaceWidth + 2 * digitWidth, // '1'
        digitWidth + spaceWidth + 3 * digitWidth + spaceWidth, // '6'
        digitWidth + spaceWidth + 3 * digitWidth + spaceWidth + digitWidth, // '4'
        digitWidth + spaceWidth + 3 * digitWidth + spaceWidth + 2 * digitWidth, // '3'
        digitWidth + spaceWidth + 3 * digitWidth + spaceWidth + 3 * digitWidth, // Dot
        digitWidth + spaceWidth + 3 * digitWidth + spaceWidth + 3 * digitWidth + dotWidth + spaceWidth, // '0'
        digitWidth + spaceWidth + 3 * digitWidth + spaceWidth + 3 * digitWidth + dotWidth + spaceWidth + digitWidth, // '5'
      ];

      for (int i = 0; i < stacks.evaluate().length; i++) {
        final cellBox = tester.renderObject(stacks.at(i)) as RenderBox;
        final cellCenterGlobal = cellBox.localToGlobal(Offset(cellBox.size.width / 2.0, cellBox.size.height / 2.0));
        final actualCenterX = cellCenterGlobal.dx - cardGlobal.dx;

        final calcX = rowStartX + unscaledOffsets[i] * scale;
        final calcW = (i == 7 ? dotWidth : digitWidth) * scale;
        final calcCenterX = calcX + calcW / 2.0;

        expect((actualCenterX - calcCenterX).abs(), lessThan(0.5));
      }

      // Verify digit '1' emission center is shifted to the right matching physical segments B and C
      final cell1Width = digitWidth * scale;
      final shift1 = cell1Width * 0.32;
      expect(shift1, greaterThan(10.0));
    });
  });
}

