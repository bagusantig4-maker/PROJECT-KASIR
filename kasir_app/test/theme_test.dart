import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku/core/theme.dart';

void main() {
  group('theme', () {
    test('appThemeLight dikonfigurasi dengan Material 3 dan seedColor yang benar', () {
      final theme = appThemeLight;
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
      expect(appSeedColor, const Color(0xFF1565C0));
    });

    test('appThemeDark dikonfigurasi dengan Material 3 dan Dark brightness', () {
      final theme = appThemeDark;
      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.dark);
      expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
    });

    test('primaryActionButtonStyle memiliki tinggi 56dp', () {
      final minSize = primaryActionButtonStyle.minimumSize?.resolve({});
      expect(minSize?.height, 56.0);
    });

    test('appTheme mengarah ke appThemeLight', () {
      expect(appTheme, isNotNull);
      expect(appTheme.brightness, Brightness.light);
    });
  });
}
