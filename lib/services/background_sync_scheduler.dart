import 'package:workmanager/workmanager.dart';

import '../utils/log.dart';
import 'background_sync_task.dart';

Future<void> scheduleBackgroundSync({Workmanager? workmanager}) async {
  try {
    final manager = workmanager ?? Workmanager();
    await manager.initialize(callbackDispatcher);
    await manager.registerPeriodicTask(
      backgroundSyncTaskName,
      backgroundSyncTaskName,
      frequency: const Duration(hours: 24),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  } catch (error, stack) {
    logError('Unable to schedule background sync', error, stack);
  }
}
