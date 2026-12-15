import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../utils/log.dart';
import 'google_account_provider.dart';
import 'sync_service.dart';
import 'task_storage_lease.dart';
import 'tasks_repository.dart';
import 'widget_service.dart';

/// Name of the recurring background sync task.
const String backgroundSyncTaskName = 'remindme_sync';

@pragma('vm:entry-point')
void callbackDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  Workmanager().executeTask((taskName, inputData) async {
    if (taskName != backgroundSyncTaskName) return true;
    return runBackgroundSync();
  });
}

Future<bool> runBackgroundSync({
  TaskStorageLease? storageLease,
  TasksRepository Function(TaskStorageLease lease)? repositoryFactory,
}) async {
  final lease = storageLease ?? TaskStorageLease();
  if (!await lease.acquire(wait: false)) return false;
  TasksRepository? repository;
  try {
    repository =
        repositoryFactory?.call(lease) ?? TasksRepository(storageLease: lease);
    await repository.init();
    if (!repository.initialized || repository.initializationError != null) {
      return false;
    }
    await repository.refreshReminders();
    if (!repository.hasLinkedAccount || repository.requiresReconnect) {
      return true;
    }
    final id = repository.selectedTasklistId;
    if (id == null) return true;
    await SyncService(repository).sync(tasklistId: id);
    final lists = repository.cachedTaskLists.where((list) => list.id == id);
    await WidgetService.updateWidget(
      await repository.getCachedTasks(id),
      taskListId: id,
      taskListName: lists.isEmpty ? 'Tasks' : lists.first.title,
    );
    return true;
  } on AccountException catch (error) {
    return error.reason == AccountFailure.interactionRequired ||
        error.reason == AccountFailure.mismatch;
  } catch (error, stack) {
    logError('Background sync deferred', error, stack);
    return false;
  } finally {
    try {
      await repository?.close();
    } finally {
      repository?.dispose();
      lease.release();
    }
  }
}
