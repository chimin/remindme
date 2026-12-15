import 'package:flutter_test/flutter_test.dart';
import 'package:remindme/services/background_sync_scheduler.dart';
import 'package:remindme/services/background_sync_task.dart';
import 'package:workmanager/workmanager.dart';

import '../scenario_runner.dart';

class _Workmanager extends Fake implements Workmanager {
  Function? dispatcher;
  final policies = <ExistingPeriodicWorkPolicy?>[];
  final registrations = <(String, String, Duration?, NetworkType?)>[];

  @override
  Future<void> initialize(
    Function callbackDispatcher, {
    bool isInDebugMode = false,
  }) async {
    dispatcher = callbackDispatcher;
  }

  @override
  Future<void> registerPeriodicTask(
    String uniqueName,
    String taskName, {
    Duration? frequency,
    Duration? flexInterval,
    Map<String, dynamic>? inputData,
    Duration? initialDelay,
    Constraints? constraints,
    ExistingPeriodicWorkPolicy? existingWorkPolicy,
    BackoffPolicy? backoffPolicy,
    Duration? backoffPolicyDelay,
    String? tag,
    ForegroundServiceConfig? foregroundServiceConfig,
  }) async {
    policies.add(existingWorkPolicy);
    registrations.add((
      uniqueName,
      taskName,
      frequency,
      constraints?.networkType,
    ));
  }
}

ScenarioCases defineScenarios() => {
  'schedule': (state) async {
    final manager = _Workmanager();
    state.next = () async {
      await scheduleBackgroundSync(workmanager: manager);
      state.next = () async {
        expect(manager.dispatcher, callbackDispatcher);
        expect(manager.registrations, [
          (
            'remindme_sync',
            'remindme_sync',
            const Duration(hours: 24),
            NetworkType.connected,
          ),
        ]);
      };
    };
  },
  'repeat': (state) async {
    final manager = _Workmanager();
    state.next = () async {
      await scheduleBackgroundSync(workmanager: manager);
      await scheduleBackgroundSync(workmanager: manager);
      state.next = () async {
        expect(manager.registrations, hasLength(2));
        expect(manager.registrations.first, manager.registrations.last);
        expect(manager.policies, everyElement(ExistingPeriodicWorkPolicy.keep));
      };
    };
  },
};
