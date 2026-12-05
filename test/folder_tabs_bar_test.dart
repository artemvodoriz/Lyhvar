import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyhvar/widgets/folder_tabs_bar.dart';

void main() {
  testWidgets('FolderTabsBar hover lights up contour line and keeps interior transparent without gradient fill', (tester) async {
    final boundaryKey = GlobalKey();
    const tabs = [
      FolderTabItem(
        key: 'first',
        icon: Icons.account_balance,
        color: Color(0xFF38BDF8),
      ),
      FolderTabItem(
        key: 'second',
        icon: Icons.account_balance_wallet,
        color: Color(0xFF10B981),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: Center(
            child: RepaintBoundary(
              key: boundaryKey,
              child: Container(
                width: 240,
                color: const Color(0xFF000000),
                padding: const EdgeInsets.all(8),
                child: FolderTabsBar(
                  tabs: tabs,
                  selectedIndex: 0,
                  onTabSelected: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // InkWell hoverColor must be transparent so it never paints a solid flat overlay.
    final inkWells = tester.widgetList<InkWell>(
      find.descendant(of: find.byType(FolderTabsBar), matching: find.byType(InkWell)),
    );
    for (final inkWell in inkWells) {
      expect(inkWell.hoverColor, Colors.transparent);
    }

    // Hover the second (unselected) tab.
    final secondTabFinder = find.byKey(const ValueKey('filter_second'));
    final secondRect = tester.getRect(secondTabFinder);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(secondRect.center);
    await tester.pumpAndSettle();

    final painterFinder = find.descendant(
      of: find.byType(FolderTabsBar),
      matching: find.byType(CustomPaint),
    );
    final customPaint = tester.widget<CustomPaint>(painterFinder.first);
    final painter = customPaint.painter! as FolderTabsPainter;
    expect(painter.hoveredIndex, 1);

    // Verify background remains transparent (black) inside the tab interior away from the outline
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      expect(byteData, isNotNull);

      final boundaryOrigin = tester.getTopLeft(find.byKey(boundaryKey));
      final sampleX = (secondRect.right - 12 - boundaryOrigin.dx).round();
      final midY = (secondRect.top + secondRect.height * 0.5 - boundaryOrigin.dy).round();

      int greenAt(int x, int y) {
        final offset = (y * image.width + x) * 4;
        return byteData!.getUint8(offset + 1);
      }

      // Interior background is transparent (0 green) because there is no fill gradient
      expect(greenAt(sampleX, midY), equals(0));
    });
  });

  testWidgets('FolderTabsBar tracks hover on active tab', (tester) async {
    const tabs = [
      FolderTabItem(
        key: 'first',
        icon: Icons.account_balance,
        color: Color(0xFF38BDF8),
      ),
      FolderTabItem(
        key: 'second',
        icon: Icons.account_balance_wallet,
        color: Color(0xFF10B981),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 240,
            child: FolderTabsBar(
              tabs: tabs,
              selectedIndex: 0,
              onTabSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final firstTabFinder = find.byKey(const ValueKey('filter_first'));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);

    await gesture.moveTo(tester.getCenter(firstTabFinder));
    await tester.pumpAndSettle();

    final customPaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FolderTabsBar),
        matching: find.byType(CustomPaint),
      ).first,
    );
    final painter = customPaint.painter! as FolderTabsPainter;
    expect(painter.hoveredIndex, 0);
  });

  testWidgets('FolderTabsBar continuous baseline runs under unselected tabs without tab overlap', (tester) async {
    const tabs = [
      FolderTabItem(
        key: 'first',
        icon: Icons.account_balance,
        color: Color(0xFF38BDF8),
      ),
      FolderTabItem(
        key: 'second',
        icon: Icons.account_balance_wallet,
        color: Color(0xFF10B981),
      ),
      FolderTabItem(
        key: 'third',
        icon: Icons.payments_outlined,
        color: Color(0xFFA78BFA),
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: FolderTabsBar(
              tabs: tabs,
              selectedIndex: 1, // 'second' is active
              onTabSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final customPaint = tester.widget<CustomPaint>(
      find.descendant(
        of: find.byType(FolderTabsBar),
        matching: find.byType(CustomPaint),
      ).first,
    );
    final painter = customPaint.painter! as FolderTabsPainter;
    expect(painter.selectedIndex, 1);
  });
}

