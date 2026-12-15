import '../scenario_runner.dart';

Future<void> scenarioStateIsIsolated(ScenarioState state) async {
  state.initialize();
}

Future<void>
foregroundStorageIsOwnedForBackgroundSyncToDeferWithoutCreatingARepository(
  ScenarioState state,
) async {
  await state.prepare('0');
}

Future<void> backgroundSyncIsPerformed(ScenarioState state) async {
  await state.advance();
}

Future<void> theResultShouldDeferWithoutCreatingARepository(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> noAccountIsLinkedForBackgroundSyncToReleaseStorage(
  ScenarioState state,
) async {
  await state.prepare('1');
}

Future<void> theResultShouldReleaseStorage(ScenarioState state) async {
  await state.advance();
}

Future<void> backgroundSyncContinues(ScenarioState state) async {
  await state.advance();
}

Future<void> interactionIsRequiredForBackgroundSyncToAvoidRetryingConsent(
  ScenarioState state,
) async {
  await state.prepare('2');
}

Future<void> theResultShouldAvoidRetryingConsent(ScenarioState state) async {
  await state.advance();
}

Future<void> aLinkedAccountWithASelectedTaskList(ScenarioState state) async {
  await state.prepare('3');
}

Future<void> remindersAndTheWidgetShouldReflectTheSelectedList(
  ScenarioState state,
) async {
  await state.advance();
}
