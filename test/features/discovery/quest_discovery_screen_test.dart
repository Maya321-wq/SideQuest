import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidequest/core/data/game_state_repository.dart';
import 'package:sidequest/core/services/local_storage_service.dart';
import 'package:sidequest/features/discovery/quest_discovery_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Discovery describes board ordering accurately and opens the Adventure Map',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences preferences =
          await SharedPreferences.getInstance();
      final GameStateRepository repository = GameStateRepository(
        storageService: SharedPreferencesLocalStorageService(
          preferences: preferences,
        ),
      );
      await repository.initialize(fetchWeather: false);
      addTearDown(repository.dispose);
      repository.setSelectedTab(2);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: QuestDiscoveryScreen(repository: repository)),
        ),
      );

      final Finder discoveryScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('FEATURED EXPEDITION'),
        240,
        scrollable: discoveryScrollable,
      );
      expect(find.textContaining('Resets'), findsNothing);

      final Finder orderingLabel = find.text('Quest board order');
      await tester.scrollUntilVisible(
        orderingLabel,
        240,
        scrollable: discoveryScrollable,
      );
      expect(orderingLabel, findsOneWidget);
      expect(find.text('Sorted by Nearby'), findsNothing);
      expect(find.text('Track Active Waypoints'), findsNothing);

      final Finder mapTitle = find.text('Open Adventure Map');
      await tester.scrollUntilVisible(
        mapTitle,
        240,
        scrollable: discoveryScrollable,
      );
      expect(
        find.text('View your stage progress on the Adventure Map.'),
        findsOneWidget,
      );
      await tester.tap(mapTitle);

      expect(repository.selectedTabNotifier.value, 0);
    },
  );
}
