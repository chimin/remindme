import '../scenario_runner.dart';

Future<void> scenarioStateIsIsolated(ScenarioState state) async {
  state.initialize();
}

Future<void> aBackgroundWorkManager(ScenarioState state) async {
  await state.prepare('schedule');
}

Future<void> backgroundSyncIsScheduled(ScenarioState state) async {
  await state.advance();
}

Future<void> theSyncTaskShouldRepeatDailyWithANetworkConnection(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> aReturningAppWithABackgroundWorkManager(
  ScenarioState state,
) async {
  await state.prepare('repeat');
}

Future<void> backgroundSyncIsScheduledTwice(ScenarioState state) async {
  await state.advance();
}

Future<void> bothRegistrationsShouldKeepTheSamePeriodicJob(
  ScenarioState state,
) async {
  await state.advance();
}
