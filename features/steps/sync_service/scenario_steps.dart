import '../scenario_runner.dart';

Future<void> scenarioStateIsIsolated(ScenarioState state) async {
  state.initialize();
}

Future<void> refreshRequestsOverlapForSyncToShareOnePushAndPull(
  ScenarioState state,
) async {
  await state.prepare('3');
}

Future<void> syncIsPerformed(ScenarioState state) async {
  await state.advance();
}

Future<void> theResultShouldShareOnePushAndPull(ScenarioState state) async {
  await state.advance();
}

Future<void> syncContinues(ScenarioState state) async {
  await state.advance();
}

Future<void> aSharedRefreshFailsForSyncToAllowRetry(ScenarioState state) async {
  await state.prepare('4');
}

Future<void> theResultShouldAllowRetry(ScenarioState state) async {
  await state.advance();
}

Future<void>
aTasklistIsSelectedForSyncToPushDirtyLocalChangesToRemoteThenPullRemote(
  ScenarioState state,
) async {
  await state.prepare('5');
}

Future<void> theResultShouldPushDirtyLocalChangesToRemoteThenPullRemote(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> tasksHaveNoLocalChangesForSyncToSkipCleanEntries(
  ScenarioState state,
) async {
  await state.prepare('6');
}

Future<void> theResultShouldSkipCleanEntries(ScenarioState state) async {
  await state.advance();
}

Future<void> noTasklistIsSelectedForSyncToDoNothing(ScenarioState state) async {
  await state.prepare('7');
}

Future<void> theResultShouldDoNothing(ScenarioState state) async {
  await state.advance();
}
