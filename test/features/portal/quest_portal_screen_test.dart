import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidequest/core/data/game_state_repository.dart';
import 'package:sidequest/core/models/field_objective.dart';
import 'package:sidequest/core/models/required_artifact.dart';
import 'package:sidequest/features/portal/quest_portal_screen.dart';

Future<void> _completeObjectives(
  GameStateRepository repository,
  String questId,
  void Function(Duration duration) elapse,
) async {
  final quest = repository.getQuestById(questId);
  for (final objective in quest.objectives) {
    if (objective.isCompleted) continue;
    if (objective.isJournalObjective) {
      await repository.createChronicleEntry(
        title: 'Portal Test Entry',
        notes: 'Recorded during QuestPortalScreen widget test.',
        questId: questId,
        questTitle: quest.title,
      );
    } else if (objective.remainingSeconds > 0) {
      repository.startObjectiveTimer(
        questId: questId,
        objectiveId: objective.id,
      );
      elapse(Duration(seconds: objective.remainingSeconds));
      repository.advanceObjectiveTimer(
        questId: questId,
        objectiveId: objective.id,
      );
    } else {
      repository.updateObjectiveProgress(
        questId: questId,
        objectiveId: objective.id,
        progress: 1.0,
        remainingSeconds: 0,
        status: ObjectiveStatus.completed,
      );
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameStateRepository repository;
  late DateTime currentTime;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    currentTime = DateTime(2026, 1, 1);
    repository = GameStateRepository(now: () => currentTime);
  });

  tearDown(() {
    repository.dispose();
  });

  testWidgets('shows objective states, progress, and quest details', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: QuestPortalScreen(
          repository: repository,
          questId: 'quest_whispering_shrine',
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Whispering Shrine Expedition'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('objective-obj_ws_1')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Done'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('objective-obj_ws_2')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('In Progress'), findsOneWidget);
    expect(find.text('Timer remaining: 05:20'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('objective-obj_ws_3')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Locked'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping an in-progress timed objective does not complete it', (
    tester,
  ) async {
    const String questId = 'quest_whispering_shrine';
    await tester.pumpWidget(
      MaterialApp(
        home: QuestPortalScreen(repository: repository, questId: questId),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final Finder timedObjective = find.byKey(const Key('objective-obj_ws_2'));
    await tester.scrollUntilVisible(
      timedObjective,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(timedObjective);
    await tester.pump(const Duration(milliseconds: 100));

    currentTime = currentTime.add(const Duration(seconds: 319));
    expect(
      repository.advanceObjectiveTimer(
        questId: questId,
        objectiveId: 'obj_ws_2',
      ),
      isTrue,
    );
    final FieldObjective objective = repository
        .getQuestById(questId)
        .objectives[1];
    expect(objective.status, ObjectiveStatus.inProgress);
    expect(objective.remainingSeconds, 1);

    currentTime = currentTime.add(const Duration(seconds: 1));
    expect(
      repository.advanceObjectiveTimer(
        questId: questId,
        objectiveId: 'obj_ws_2',
      ),
      isTrue,
    );
    expect(
      repository.getQuestById(questId).objectives[1].status,
      ObjectiveStatus.completed,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('does not offer or award rewards for incomplete quests', (
    tester,
  ) async {
    const questId = 'quest_whispering_shrine';
    final xpBefore = repository.playerProfile.totalXp;

    await tester.pumpWidget(
      MaterialApp(
        home: QuestPortalScreen(repository: repository, questId: questId),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.textContaining('CLAIM +'), findsNothing);
    expect(repository.completeQuest(questId), 0);
    expect(repository.playerProfile.totalXp, xpBefore);
    expect(find.text('Quest Complete'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('blocks claim when required artifact is stowed', (tester) async {
    const questId = 'quest_whispering_shrine';
    final xpBefore = repository.playerProfile.totalXp;
    await tester.runAsync(
      () => _completeObjectives(
        repository,
        questId,
        (Duration duration) => currentTime = currentTime.add(duration),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: QuestPortalScreen(repository: repository, questId: questId),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final enterButton = find.byKey(const Key('quest-portal-enter-button'));
    await tester.ensureVisible(enterButton);
    await tester.tap(enterButton);
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Quest Complete'), findsNothing);
    expect(repository.getQuestById(questId).isCompleted, isFalse);
    expect(repository.playerProfile.totalXp, xpBefore);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'claims configured XP reward once and shows Quest Complete modal',
    (tester) async {
      const questId = 'quest_whispering_shrine';
      final xpBefore = repository.playerProfile.totalXp;
      final completedCountBefore =
          repository.playerProfile.completedQuestsCount;
      final rubiesBefore = repository.playerProfile.rubies;
      final quest = repository.getQuestById(questId);
      final reward = quest.xpReward;

      await tester.runAsync(() async {
        for (final RequiredArtifact artifact in quest.requiredArtifacts) {
          if (!artifact.isEquipped) {
            repository.toggleRequiredArtifact(questId, artifact.id);
          }
        }
        await _completeObjectives(
          repository,
          questId,
          (Duration duration) => currentTime = currentTime.add(duration),
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: QuestPortalScreen(repository: repository, questId: questId),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('CLAIM +$reward XP'), findsOneWidget);
      final enterButton = find.byKey(const Key('quest-portal-enter-button'));
      await tester.ensureVisible(enterButton);
      await tester.tap(enterButton);
      await tester.pump(const Duration(milliseconds: 200));

      expect(repository.getQuestById(questId).isCompleted, isTrue);
      expect(repository.playerProfile.totalXp, xpBefore + reward);
      expect(
        repository.playerProfile.completedQuestsCount,
        completedCountBefore + 1,
      );
      expect(repository.playerProfile.rubies, rubiesBefore + 15);
      expect(find.text('Quest Complete'), findsOneWidget);

      // Repeat completion must award zero extra XP.
      expect(repository.completeQuest(questId), 0);
      expect(repository.playerProfile.totalXp, xpBefore + reward);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
