import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidequest/main.dart';

void main() {
  testWidgets('SideQuest app initializes shell and switches primary tabs', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});

    await tester.pumpWidget(const SideQuestApp());
    expect(find.byType(MaterialApp), findsOneWidget);

    // Wait for async SharedPreferences initialization inside SideQuestApp.
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text('Map').evaluate().isNotEmpty) break;
    }

    // Verify bottom navigation labels exist once initialized.
    expect(find.text('Map'), findsOneWidget);
    expect(find.text('Quests'), findsOneWidget);
    expect(find.text('Discovery'), findsOneWidget);
    expect(find.text('Journey'), findsOneWidget);

    // Navigate to Discovery tab.
    await tester.tap(find.text('Discovery'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Discovery'), findsWidgets);

    // Navigate to Journey tab.
    await tester.tap(find.text('Journey'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Journey'), findsWidgets);
  });
}
