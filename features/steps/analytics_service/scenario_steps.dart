import '../scenario_runner.dart';

Future<void> scenarioStateIsIsolated(ScenarioState state) async {
  state.initialize();
}

Future<void> analyticsIsDisabled(ScenarioState state) async {
  await state.prepare('0');
}

Future<void> initializationRuns(ScenarioState state) async {
  await state.advance();
}

Future<void> theBackendShouldStayUnused(ScenarioState state) async {
  await state.advance();
}

Future<void> analyticsIsEnabled(ScenarioState state) async {
  await state.prepare('1');
}

Future<void> collectionShouldBeEnabled(ScenarioState state) async {
  await state.advance();
}

Future<void> backendInitializationFails(ScenarioState state) async {
  await state.prepare('2');
}

Future<void> analyticsShouldStayInactiveWithoutThrowing(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> initializationIsStillInProgress(ScenarioState state) async {
  await state.prepare('3');
}

Future<void> anEventIsLoggedBeforeInitializationFinishes(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> theEventShouldBeSentOnceInitializationFinishes(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> analyticsIsActive(ScenarioState state) async {
  await state.prepare('4');
}

Future<void> everyFeatureEventIsLogged(ScenarioState state) async {
  await state.advance();
}

Future<void> allEventsAndPropertiesShouldReachTheBackendWithoutPersonalData(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> analyticsLoggingThrowsAnError(ScenarioState state) async {
  await state.prepare('5');
}

Future<void> anEventIsLogged(ScenarioState state) async {
  await state.advance();
}

Future<void> loggingShouldFailSilently(ScenarioState state) async {
  await state.advance();
}

Future<void> analyticsIsDisabledForLogging(ScenarioState state) async {
  await state.prepare('6');
}

Future<void> noBackendEventsShouldBeRecorded(ScenarioState state) async {
  await state.advance();
}

Future<void> anAppWithTheAnalyticsRouteObserver(ScenarioState state) async {
  await state.prepare('7');
}

Future<void> namedAndUnnamedRoutesAreNavigated(ScenarioState state) async {
  await state.advance();
}

Future<void> onlyNamedRoutesShouldBeLoggedAsScreenViews(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> aSignedInAppWithAnalyticsEnabled(ScenarioState state) async {
  await state.prepare('8');
}

Future<void> tasksListsRemindersAndWidgetAppearanceAreUsed(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> theCorrespondingFeatureEventsShouldBeRecorded(
  ScenarioState state,
) async {
  await state.advance();
}

Future<void> aSignedInAppReceivingAWidgetAddTaskLaunch(
  ScenarioState state,
) async {
  await state.prepare('9');
}

Future<void> theUserSavesTheTaskFromTheWidget(ScenarioState state) async {
  await state.advance();
}

Future<void> widgetLaunchAndWidgetTaskCreateEventsShouldBeRecorded(
  ScenarioState state,
) async {
  await state.advance();
}
