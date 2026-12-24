# SideQuest Team Workflow

## Screen ownership
- Member 1: lib/features/map/
- Member 2: lib/features/discovery/
- Member 3: lib/features/portal/
- Member 4: lib/features/journey/

## Shared foundation
The integration lead coordinates:
- lib/main.dart
- lib/core/models/
- lib/core/navigation/
- lib/core/data/
- lib/core/theme/
- lib/core/widgets/
- lib/features/shared/
- pubspec.yaml

Ask before changing shared models, navigation, dependencies, or game state.

## Version control
This workspace currently has no Git repository metadata or configured remote.
Do not assume branch, pull, push, or pull-request workflows are available here.
The team should agree on and configure a shared version-control workflow before
using collaborative Git instructions.

## Navigation
Bottom tabs: Map, Quests, Discovery, Journey.
Quest Portal opens as a detail screen from a selected quest.
