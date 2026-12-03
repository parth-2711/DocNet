import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:docnet/core/theme/app_colors.dart';
import 'package:docnet/core/theme/app_theme.dart';

void main() {
  group('AppTheme & AppColors Token Tests', () {
    test('Light theme tokens match architectural neutral palette', () {
      final lightTheme = AppTheme.lightTheme;
      expect(lightTheme.brightness, equals(Brightness.light));
      expect(lightTheme.colorScheme.primary, equals(const Color(0xFF0F172A)));
      expect(
        lightTheme.colorScheme.primaryContainer,
        equals(const Color(0xFFEFF6FF)),
      );
      expect(lightTheme.colorScheme.secondary, equals(const Color(0xFF2563EB)));
      expect(
        lightTheme.scaffoldBackgroundColor,
        equals(const Color(0xFFF6F7F9)),
      );
      expect(lightTheme.colorScheme.surface, equals(const Color(0xFFFFFFFF)));
      expect(lightTheme.colorScheme.error, equals(const Color(0xFFDC2626)));
    });

    test('Dark theme tokens match architectural neutral palette', () {
      final darkTheme = AppTheme.darkTheme;
      expect(darkTheme.brightness, equals(Brightness.dark));
      expect(darkTheme.colorScheme.primary, equals(const Color(0xFFF8FAFC)));
      expect(
        darkTheme.colorScheme.primaryContainer,
        equals(const Color(0xFF1E293B)),
      );
      expect(darkTheme.colorScheme.secondary, equals(const Color(0xFF60A5FA)));
      expect(
        darkTheme.scaffoldBackgroundColor,
        equals(const Color(0xFF0B0D11)),
      );
      expect(darkTheme.colorScheme.surface, equals(const Color(0xFF14171F)));
      expect(darkTheme.colorScheme.error, equals(const Color(0xFFF87171)));
    });

    test('AppColors contains defined success, warning, outline tokens', () {
      expect(AppColors.lightSuccess, equals(const Color(0xFF15803D)));
      expect(AppColors.lightWarning, equals(const Color(0xFFB45309)));
      expect(AppColors.lightOutline, equals(const Color(0xFFE4E7EC)));
      expect(AppColors.darkSuccess, equals(const Color(0xFF4ADE80)));
      expect(AppColors.darkWarning, equals(const Color(0xFFFBBF24)));
      expect(AppColors.darkOutline, equals(const Color(0xFF262B36)));
    });

    testWidgets(
      'FilterChip selected and unselected labels have distinct high-contrast colors',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Row(
                children: [
                  FilterChip(
                    label: Builder(
                      builder: (ctx) => Text(
                        'Selected',
                        key: const ValueKey('selected_chip_text'),
                        style: DefaultTextStyle.of(ctx).style,
                      ),
                    ),
                    selected: true,
                    onSelected: (_) {},
                  ),
                  FilterChip(
                    label: Builder(
                      builder: (ctx) => Text(
                        'Unselected',
                        key: const ValueKey('unselected_chip_text'),
                        style: DefaultTextStyle.of(ctx).style,
                      ),
                    ),
                    selected: false,
                    onSelected: (_) {},
                  ),
                ],
              ),
            ),
          ),
        );

        final selectedText = tester.widget<Text>(
          find.byKey(const ValueKey('selected_chip_text')),
        );
        final unselectedText = tester.widget<Text>(
          find.byKey(const ValueKey('unselected_chip_text')),
        );

        expect(selectedText.style?.color, equals(Colors.white));
        expect(unselectedText.style?.color, equals(AppColors.lightTextPrimary));
      },
    );
  });
}
