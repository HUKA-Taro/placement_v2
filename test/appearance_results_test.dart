import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:placement/shared/app_theme.dart';
import 'package:placement/screens/splash/splash.dart';
import 'package:placement/resources/modelResources.dart';

void main() {
  test('light theme retains light blue and a white surface', () {
    expect(AppTheme.light.colorScheme.primary, const Color(0xFF73A1FD));
    expect(AppTheme.light.appBarTheme.backgroundColor, const Color(0xFF73A1FD));
    expect(AppTheme.light.scaffoldBackgroundColor, Colors.white);
  });
  test('date sorting has two directions without altering year choices', () {
    final options = ModelResources.SORT_OPTIONS;
    expect(options.map((option) => option.key).toSet(), {0, 1, 2, 3});
    expect(options.firstWhere((option) => option.key == 0).value, contains('oldest'));
    expect(options.firstWhere((option) => option.key == 3).value, contains('latest'));
    expect(ModelResources.yearOptions().map((year) => year.key).toList(), [0, 1, 2, 3, 4]);
  });
  for (final dark in [false, true]) {
    testWidgets('startup background follows selected theme: dark=$dark', (tester) async {
      await tester.pumpWidget(MaterialApp(theme: dark ? AppTheme.dark : AppTheme.light, home: const PlacementStartupScreen()));
      expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, dark ? const Color(0xFF1C1D21) : const Color(0xFFF4F7FC));
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
