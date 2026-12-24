import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sidequest/core/data/game_state_repository.dart';
import 'package:sidequest/core/models/field_objective.dart';
import 'package:sidequest/core/models/quest.dart';
import 'package:sidequest/core/models/required_artifact.dart';

Future<void> completeAllRequirements(
  GameStateRepository repository,
  String questId,
  void Function(Duration duration) elapse,
) async {
  final Quest quest = repository.getQuestById(questId);
  for (final RequiredArtifact artifact in quest.requiredArtifacts) {
    if (!artifact.isEquipped) {
      repository.toggleRequiredArtifact(questId, artifact.id);
    }
  }
  for (final FieldObjective objective in quest.objectives) {
    if (objective.isCompleted) continue;
    if (objective.isJournalObjective) {
      await repository.createChronicleEntry(
        title: 'Field Note for $questId',
        notes: 'Recorded during automated test verification.',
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

  test('closely spaced reward claims grant XP only once', () async {
    const String questId = 'quest_whispering_shrine';
    final int xpBefore = repository.playerProfile.totalXp;
    final int reward = repository.getQuestById(questId).xpReward;

    await completeAllRequirements(
      repository,
      questId,
      (Duration duration) => currentTime = currentTime.add(duration),
    );

    final List<int> claims = await Future.wait<int>(<Future<int>>[
      Future<int>(() => repository.completeQuest(questId)),
      Future<int>(() => repository.completeQuest(questId)),
    ]);

    expect(claims.where((int amount) => amount >= reward), hasLength(1));
    expect(claims.where((int amount) => amount == 0), hasLength(1));
    expect(
      repository.playerProfile.totalXp,
      xpBefore + reward + repository.lastBadgeXpBonusAwarded,
    );
    expect(repository.isQuestRewardClaimed(questId), isTrue);
  });

  test('unequipped required artifacts block quest completion', () async {
    const String questId = 'quest_whispering_shrine';
    final Quest quest = repository.getQuestById(questId);
    for (final FieldObjective objective in quest.objectives) {
      if (objective.isCompleted) continue;
      if (objective.isJournalObjective) {
        await repository.createChronicleEntry(
          title: 'Artifact Test Entry',
          notes: 'Testing artifact gate.',
          questId: questId,
          questTitle: quest.title,
        );
      } else if (objective.remainingSeconds > 0) {
        repository.startObjectiveTimer(
          questId: questId,
          objectiveId: objective.id,
        );
        currentTime = currentTime.add(
          Duration(seconds: objective.remainingSeconds),
        );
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
    expect(repository.getQuestById(questId).allObjectivesCompleted, isTrue);
    expect(
      repository.getQuestById(questId).allRequiredArtifactsEquipped,
      isFalse,
    );
    expect(repository.completeQuest(questId), 0);
  });

  test('an incomplete quest cannot complete or claim its reward', () {
    const String questId = 'quest_whispering_shrine';
    final int xpBefore = repository.playerProfile.totalXp;

    expect(repository.completeQuest(questId), 0);
    expect(repository.getQuestById(questId).isCompleted, isFalse);
    expect(repository.playerProfile.totalXp, xpBefore);
  });
}
