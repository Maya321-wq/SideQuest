import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sidequest/core/data/game_state_repository.dart';
import 'package:sidequest/core/models/field_objective.dart';
import 'package:sidequest/core/navigation/app_routes.dart';
import 'package:sidequest/core/services/local_storage_service.dart';
import 'package:sidequest/core/theme/app_colors.dart';
import 'package:sidequest/core/models/quest.dart';
import 'package:sidequest/features/discovery/widgets/quest_form_sheet.dart';
import 'package:sidequest/features/discovery/quest_discovery_screen.dart';
import 'package:sidequest/features/discovery/widgets/quest_card.dart';
import 'package:sidequest/features/journey/widgets/chronicle_sheet.dart';
import 'package:sidequest/features/journey/widgets/hero_profile_form_sheet.dart';
import 'package:sidequest/features/portal/quest_portal_screen.dart';
import 'package:sidequest/features/shared/chronicle_form_sheet.dart';
import 'package:sidequest/main.dart';

class _FailingStorageService implements LocalStorageService {
  PersistedGameSnapshot? snapshot;
  bool failNextSave = false;

  @override
  Future<PersistedGameSnapshot?> loadSnapshot() async => snapshot;

  @override
  Future<void> saveSnapshot(PersistedGameSnapshot value) async {
    if (failNextSave) {
      failNextSave = false;
      throw const StorageException('Simulated storage failure.');
    }
    snapshot = value;
  }

  @override
  Future<void> clearSnapshot() async {
    snapshot = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<GameStateRepository> createTestRepository({
    DateTime Function()? now,
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final GameStateRepository repo = GameStateRepository(
      storageService: SharedPreferencesLocalStorageService(preferences: prefs),
      now: now,
    );
    await repo.initialize(fetchWeather: false);
    return repo;
  }

  Future<(GameStateRepository, _FailingStorageService)>
  createTestRepositoryWithStorage() async {
    final _FailingStorageService storage = _FailingStorageService();
    final GameStateRepository repo = GameStateRepository(
      storageService: storage,
    );
    await repo.initialize(fetchWeather: false);
    return (repo, storage);
  }

  Future<(GameStateRepository, _FailingStorageService)>
  createFailingTestRepository() async {
    final (GameStateRepository repo, _FailingStorageService storage) =
        await createTestRepositoryWithStorage();
    storage.failNextSave = true;
    return (repo, storage);
  }

  Widget wrapSheet(Widget child) {
    return MaterialApp(
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: AppColors.background,
      ),
      home: Scaffold(body: child),
    );
  }

  testWidgets(
    'QuestFormSheet rejects empty inputs and saves valid custom quest',
    (WidgetTester tester) async {
      final GameStateRepository repo = await createTestRepository();
      addTearDown(repo.dispose);
      final int initialCount = repo.quests.length;

      await tester.pumpWidget(wrapSheet(QuestFormSheet(repository: repo)));

      // Submit empty form -> expect validation error messages
      await tester.ensureVisible(find.text('Publish to Bounty Board'));
      await tester.tap(find.text('Publish to Bounty Board'));
      await tester.pumpAndSettle();

      expect(find.text('Quest title is required.'), findsOneWidget);
      expect(repo.quests.length, initialCount);

      // Fill valid fields
      final Finder fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Moonlit Ridge Hike');
      await tester.enterText(fields.at(1), 'Cedar Crest');
      await tester.enterText(
        fields.at(2),
        'Hike up the cedar crest path without headphones.',
      );
      await tester.enterText(
        fields.at(3),
        'Reach the cedar lookout bench before twilight',
      );

      await tester.ensureVisible(find.text('Publish to Bounty Board'));
      await tester.tap(find.text('Publish to Bounty Board'));
      await tester.pumpAndSettle();

      expect(repo.quests.length, initialCount + 1);
      expect(repo.quests.any((q) => q.title == 'Moonlit Ridge Hike'), isTrue);
    },
  );

  testWidgets(
    'HeroProfileFormSheet validates, pre-populates, preserves state on cancel, and saves edits',
    (WidgetTester tester) async {
      final GameStateRepository repo = await createTestRepository();
      addTearDown(repo.dispose);

      // 1. Open as a real modal bottom sheet and cancel via close button -> no mutation
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            scaffoldBackgroundColor: AppColors.background,
          ),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => TextButton(
                onPressed: () =>
                    HeroProfileFormSheet.show(context, repository: repo),
                child: const Text('Open Profile'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Kaelen Swiftwind'), findsOneWidget);
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Unsaved Draft Hero',
      );
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(repo.playerProfile.name, 'Kaelen Swiftwind');

      // 2. Render inline sheet for validation and successful save
      await tester.pumpWidget(
        wrapSheet(HeroProfileFormSheet(repository: repo)),
      );

      final Finder nameField = find.byType(TextFormField).at(0);
      await tester.enterText(nameField, '');
      await tester.ensureVisible(find.text('Save Hero Profile'));
      await tester.tap(find.text('Save Hero Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Hero name is required.'), findsOneWidget);

      await tester.enterText(nameField, 'Lyra Starweaver');
      await tester.ensureVisible(find.text('Save Hero Profile'));
      await tester.tap(find.text('Save Hero Profile'));
      await tester.pumpAndSettle();

      expect(repo.playerProfile.name, 'Lyra Starweaver');
    },
  );

  testWidgets(
    'ChronicleFormSheet validates and creates a persisted journal entry',
    (WidgetTester tester) async {
      final GameStateRepository repo = await createTestRepository();
      addTearDown(repo.dispose);
      final int initialEntries = repo.chronicleEntries.length;

      await tester.pumpWidget(wrapSheet(ChronicleFormSheet(repository: repo)));

      await tester.ensureVisible(find.text('Inscribe in Chronicle'));
      await tester.tap(find.text('Inscribe in Chronicle'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a title for your field entry.'), findsOneWidget);
      expect(repo.chronicleEntries.length, initialEntries);

      final Finder fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Silver Moss Discovery');
      await tester.enterText(
        fields.at(1),
        'Found glowing moss beside the old lantern bridge.',
      );

      await tester.ensureVisible(find.text('Inscribe in Chronicle'));
      await tester.tap(find.text('Inscribe in Chronicle'));
      await tester.pumpAndSettle();

      expect(repo.chronicleEntries.length, initialEntries + 1);
      expect(repo.chronicleEntries.first.title, 'Silver Moss Discovery');
    },
  );

  testWidgets(
    'QuestFormSheet stays open and reverts quest after save failure',
    (WidgetTester tester) async {
      final (GameStateRepository repo, _) = await createFailingTestRepository();
      addTearDown(repo.dispose);
      final int initialCount = repo.quests.length;

      await tester.pumpWidget(wrapSheet(QuestFormSheet(repository: repo)));
      final Finder fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Moonlit Ridge Hike');
      await tester.enterText(fields.at(1), 'Cedar Crest');
      await tester.enterText(
        fields.at(2),
        'Hike up the cedar crest path without headphones.',
      );
      await tester.enterText(
        fields.at(3),
        'Reach the cedar lookout bench before twilight',
      );
      await tester.ensureVisible(find.text('Publish to Bounty Board'));
      await tester.tap(find.text('Publish to Bounty Board'));
      await tester.pumpAndSettle();

      expect(find.text('Simulated storage failure.'), findsOneWidget);
      expect(find.text('Publish to Bounty Board'), findsOneWidget);
      expect(repo.quests, hasLength(initialCount));
    },
  );

  testWidgets(
    'HeroProfileFormSheet stays open and reverts after save failure',
    (WidgetTester tester) async {
      final (GameStateRepository repo, _) = await createFailingTestRepository();
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        wrapSheet(HeroProfileFormSheet(repository: repo)),
      );
      await tester.enterText(
        find.byType(TextFormField).first,
        'Lyra Starweaver',
      );
      await tester.ensureVisible(find.text('Save Hero Profile'));
      await tester.tap(find.text('Save Hero Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Simulated storage failure.'), findsOneWidget);
      expect(find.text('Save Hero Profile'), findsOneWidget);
      expect(repo.playerProfile.name, 'Kaelen Swiftwind');
    },
  );

  testWidgets(
    'HeroProfileFormSheet stays open and reverts reset after failure',
    (WidgetTester tester) async {
      final (GameStateRepository repo, _FailingStorageService storage) =
          await createFailingTestRepository();
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        wrapSheet(HeroProfileFormSheet(repository: repo)),
      );
      await tester.tap(find.text('Reset Saved Realm Data'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset Data'));
      await tester.pumpAndSettle();

      expect(find.text('Simulated storage failure.'), findsOneWidget);
      expect(find.text('Save Hero Profile'), findsOneWidget);
      expect(repo.playerProfile.name, 'Kaelen Swiftwind');
      expect(storage.snapshot?.playerProfile.name, 'Kaelen Swiftwind');
    },
  );

  testWidgets(
    'ChronicleFormSheet stays open and reverts entry after save failure',
    (WidgetTester tester) async {
      final (GameStateRepository repo, _) = await createFailingTestRepository();
      addTearDown(repo.dispose);
      final int initialCount = repo.chronicleEntries.length;

      await tester.pumpWidget(wrapSheet(ChronicleFormSheet(repository: repo)));
      final Finder fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Silver Moss Discovery');
      await tester.enterText(
        fields.at(1),
        'Found glowing moss beside the old lantern bridge.',
      );
      await tester.ensureVisible(find.text('Inscribe in Chronicle'));
      await tester.tap(find.text('Inscribe in Chronicle'));
      await tester.pumpAndSettle();

      expect(find.text('Simulated storage failure.'), findsOneWidget);
      expect(find.text('Inscribe in Chronicle'), findsOneWidget);
      expect(repo.chronicleEntries, hasLength(initialCount));
    },
  );

  testWidgets(
    'SideQuestShell renders 4 tabs cleanly, switches tabs, and pushes QuestPortal route',
    (WidgetTester tester) async {
      final GameStateRepository repo = await createTestRepository();
      addTearDown(repo.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(
            scaffoldBackgroundColor: AppColors.background,
          ),
          initialRoute: AppRoutes.shell,
          onGenerateRoute: (RouteSettings settings) {
            if (settings.name == AppRoutes.questPortal) {
              final QuestPortalRouteArgs? args =
                  settings.arguments as QuestPortalRouteArgs?;
              return MaterialPageRoute<void>(
                builder: (_) => QuestPortalScreen(
                  repository: repo,
                  questId: args?.questId ?? AppRoutes.defaultPortalQuestId,
                ),
              );
            }
            return MaterialPageRoute<void>(
              builder: (_) => SideQuestShell(repository: repo),
            );
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));

      // Adventure Map visible initially with Stage 21
      expect(find.text('Stage 21: Whispering Grove'), findsOneWidget);

      // Switch across Quests, Discovery, Journey tabs
      await tester.tap(find.text('Discovery'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Quest Discovery'), findsOneWidget);

      await tester.tap(find.text('Journey'));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Kaelen Swiftwind'), findsOneWidget);

      await tester.tap(find.text('Map'));
      await tester.pump(const Duration(milliseconds: 50));

      // Open Quest Portal from Stage 21 CTA and navigate back
      // (Use bounded pumps because StageNodeWidget uses a repeating pulse animation)
      await tester.tap(find.text('Start Quest'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Quest Portal'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(QuestPortalScreen),
          matching: find.byIcon(Icons.arrow_back_rounded),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Stage 21: Whispering Grove'), findsOneWidget);
    },
  );

  testWidgets(
    'QuestPortalScreen enforces sequential objectives and blocks premature ENTER PORTAL bypass',
    (WidgetTester tester) async {
      DateTime currentTime = DateTime(2026, 1, 1);
      final GameStateRepository repo = await createTestRepository(
        now: () => currentTime,
      );
      addTearDown(repo.dispose);
      final int initialXp = repo.playerProfile.totalXp;

      await tester.pumpWidget(
        wrapSheet(
          QuestPortalScreen(
            repository: repo,
            questId: 'quest_whispering_shrine',
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Tapping ENTER PORTAL while objectives 2 & 3 remain incomplete must NOT bypass or award XP
      final Finder enterPortalButton = find.byKey(
        const Key('quest-portal-enter-button'),
      );
      await tester.ensureVisible(enterPortalButton);
      await tester.tap(enterPortalButton);
      await tester.pump(const Duration(milliseconds: 100));
      final BuildContext portalContext = tester.element(
        find.byType(QuestPortalScreen),
      );
      ScaffoldMessenger.maybeOf(portalContext)?.hideCurrentSnackBar();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Quest Complete'), findsNothing);
      expect(repo.getQuestById('quest_whispering_shrine').isCompleted, isFalse);
      expect(repo.playerProfile.totalXp, initialXp);

      // Locked objective 3 stays locked when tapped
      final Finder portalScrollView = find.descendant(
        of: find.byType(QuestPortalScreen),
        matching: find.byType(ListView),
      );
      for (int i = 0; i < 3; i++) {
        await tester.drag(portalScrollView.first, const Offset(0, -260));
        await tester.pump(const Duration(milliseconds: 100));
      }
      final Finder lockedObjective = find.byKey(
        const Key('objective-obj_ws_3'),
      );
      await tester.ensureVisible(lockedObjective);
      await tester.tap(lockedObjective);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        repo.getQuestById('quest_whispering_shrine').objectives[2].status.name,
        'locked',
      );

      // Completing objective 2 unlocks objective 3, then inscribing a Chronicle entry unlocks CLAIM CTA
      final Finder timedObjective = find.byKey(const Key('objective-obj_ws_2'));
      await tester.ensureVisible(timedObjective);
      await tester.tap(timedObjective);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        repo.getQuestById('quest_whispering_shrine').objectives[1].status,
        ObjectiveStatus.inProgress,
      );
      currentTime = currentTime.add(const Duration(seconds: 320));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        repo.getQuestById('quest_whispering_shrine').objectives[1].status,
        ObjectiveStatus.completed,
      );
      expect(
        repo.getQuestById('quest_whispering_shrine').objectives[2].status.name,
        'inProgress',
      );

      await repo.createChronicleEntry(
        title: 'Shrine Whisper',
        notes: 'Recorded twilight stillness at the moss archway.',
        questId: 'quest_whispering_shrine',
        questTitle: 'Whispering Shrine Expedition',
      );
      await tester.pump(const Duration(milliseconds: 100));

      repo.toggleRequiredArtifact('quest_whispering_shrine', 'req_parchment');
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('CLAIM +350 XP'), findsOneWidget);
      await tester.ensureVisible(enterPortalButton);
      await tester.tap(enterPortalButton);
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Quest Complete'), findsOneWidget);
      expect(repo.playerProfile.totalXp, initialXp + 350);
    },
  );

  testWidgets(
    'quest deletion shows persistence failure and restores the quest',
    (WidgetTester tester) async {
      final (GameStateRepository repo, _FailingStorageService storage) =
          await createTestRepositoryWithStorage();
      addTearDown(repo.dispose);
      final Quest quest = await repo.createQuest(
        title: 'Delete Failure Quest',
        locationName: 'Cedar Overlook',
        description: 'A quest used to verify deletion rollback.',
        durationMinutes: 20,
        xpReward: 100,
        bonusReward: 'Test Seal',
        category: QuestCategory.wilderness,
        difficulty: QuestDifficulty.moderate,
        primaryObjectiveTitle: 'Walk to the overlook',
      );
      storage.failNextSave = true;

      await tester.pumpWidget(
        wrapSheet(QuestDiscoveryScreen(repository: repo, activeOnly: true)),
      );
      final Finder discoveryList = find
          .descendant(
            of: find.byType(QuestDiscoveryScreen),
            matching: find.byType(ListView),
          )
          .first;
      final Finder discoveryScrollable = find
          .descendant(of: discoveryList, matching: find.byType(Scrollable))
          .first;
      final Finder questTitle = find.text(quest.title);
      await tester.scrollUntilVisible(
        questTitle,
        260,
        scrollable: discoveryScrollable,
      );
      final Finder questCard = find.ancestor(
        of: questTitle,
        matching: find.byType(QuestCard),
      );
      final Finder deleteIcon = find.descendant(
        of: questCard,
        matching: find.byIcon(Icons.delete_outline_rounded),
      );
      await tester.ensureVisible(deleteIcon);
      await tester.pumpAndSettle();
      await tester.tap(deleteIcon);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(
        repo.quests.any((Quest current) => current.id == quest.id),
        isTrue,
      );
      expect(
        find.text(
          'Could not delete "${quest.title}": Simulated storage failure.',
        ),
        findsOneWidget,
      );
      expect(find.text('Deleted "${quest.title}".'), findsNothing);
    },
  );

  testWidgets(
    'Chronicle deletion shows persistence failure and restores the entry',
    (WidgetTester tester) async {
      final (GameStateRepository repo, _FailingStorageService storage) =
          await createTestRepositoryWithStorage();
      addTearDown(repo.dispose);
      final entry = await repo.createChronicleEntry(
        title: 'Delete Failure Entry',
        notes: 'An entry used to verify deletion rollback.',
        attachLastGps: false,
      );
      storage.failNextSave = true;

      await tester.pumpWidget(wrapSheet(ChronicleSheet(repository: repo)));
      final Finder deleteButton = find.byTooltip('Delete Entry').first;
      await tester.ensureVisible(deleteButton);
      await tester.tap(deleteButton);
      await tester.pumpAndSettle();

      expect(
        repo.chronicleEntries.any((current) => current.id == entry.id),
        isTrue,
      );
      expect(
        find.text(
          'Could not remove "${entry.title}" from Chronicle: Simulated storage failure.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Removed "${entry.title}" from Chronicle.'),
        findsNothing,
      );
    },
  );
}
