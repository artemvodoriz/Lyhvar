import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lyhvar/services/theme_service.dart';
import 'package:lyhvar/widgets/metal_background.dart';

void main() {
  group('ThemeService & MetalBackground Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      ThemeService.currentTheme.value = ThemeService.presets.first;
    });

    test('ThemeService switches and persists selected theme preset', () async {
      await ThemeService.init();
      expect(ThemeService.currentTheme.value.id, 'wallpaper1');

      await ThemeService.setTheme('wallpaper2');
      expect(ThemeService.currentTheme.value.id, 'wallpaper2');
      expect(
        ThemeService.currentTheme.value.wallpaperAsset,
        'assets/textures/wallpaper2.webp',
      );

      // Re-initialize from SharedPreferences
      ThemeService.currentTheme.value = ThemeService.presets.first;
      await ThemeService.init();
      expect(ThemeService.currentTheme.value.id, 'wallpaper2');
    });

    testWidgets('MetalBackground updates wallpaper live when ThemeService changes', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MetalBackground(
              child: SizedBox.expand(),
            ),
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('metal_background_wallpaper_wallpaper1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('metal_background_wallpaper_wallpaper2')),
        findsNothing,
      );

      await ThemeService.setTheme('wallpaper2');
      await tester.pump();

      expect(
        find.byKey(const ValueKey('metal_background_wallpaper_wallpaper2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('metal_background_wallpaper_wallpaper1')),
        findsNothing,
      );
    });
  });
}
