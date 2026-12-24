import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sidequest/core/models/stage_node.dart';
import 'package:sidequest/features/map/widgets/stage_node_widget.dart';

void main() {
  const StageNode activeStage = StageNode(
    stageNumber: 21,
    title: 'Whispering Grove',
    description: 'A forest waypoint.',
    status: StageStatus.active,
    xpReward: 350,
    linkedQuestId: 'quest_whispering_shrine',
    normalizedX: 0.5,
    normalizedY: 0.5,
    isBossStage: true,
  );

  Widget buildSubject({required bool disableAnimations}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: disableAnimations),
        child: Scaffold(
          body: Center(
            child: StageNodeWidget(
              stage: activeStage,
              isSelected: false,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
  }

  double activeNodeScale(WidgetTester tester) {
    final Transform transform = tester.widget<Transform>(
      find
          .descendant(
            of: find.byType(StageNodeWidget),
            matching: find.byType(Transform),
          )
          .first,
    );
    return transform.transform.getMaxScaleOnAxis();
  }

  testWidgets('active stage node pulses when reduced motion is off', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildSubject(disableAnimations: false));
    final double initialScale = activeNodeScale(tester);

    await tester.pump(const Duration(milliseconds: 1100));

    expect(activeNodeScale(tester), greaterThan(initialScale));
  });

  testWidgets('active stage node stays still when reduced motion is on', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildSubject(disableAnimations: true));
    final double initialScale = activeNodeScale(tester);

    await tester.pump(const Duration(seconds: 5));

    expect(activeNodeScale(tester), initialScale);
  });
}
