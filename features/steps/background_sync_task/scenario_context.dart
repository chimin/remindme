import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/tasks/v1.dart' show Task;
import 'package:remindme/services/background_sync_task.dart';
import 'package:remindme/services/google_account_provider.dart';
import 'package:remindme/services/task_storage_lease.dart';
import 'package:remindme/services/tasks_repository.dart';

import '../scenario_runner.dart';

class _WorkerRepository extends TasksRepository {
  _WorkerRepository(this.lease);
  final TaskStorageLease lease;
  bool linked = true;
  String? pulledList;
  bool refreshed = false;
  bool closed = false;
  Object? failure;

  @override
  String get selectedTasklistId => 'list-1';

  @override
  Future<List<CachedTask>> getCacheEntries(String id) async => [];

  @override
  Future<List<Task>> getCachedTasks(String id) async => [
    Task(id: 'task', title: 'Groceries'),
  ];

  @override
  Future<void> refreshReminders({bool notifyNow = false}) async {
    refreshed = !notifyNow;
  }

  @override
  bool get hasLinkedAccount => linked;

  @override
  bool get requiresReconnect => false;

  @override
  Future<void> init() async {
    initialized = true;
  }

  @override
  Future<void> pullFromRemote(String id) async {
    if (failure != null) throw failure!;
    pulledList = id;
  }

  @override
  Future<void> close() async {
    closed = true;
    lease.release();
  }
}

ScenarioCases defineScenarios() {
  final scenarios = <String, ScenarioFactory>{};

  TestWidgetsFlutterBinding.ensureInitialized();
  scenarios['0'] = (state) async {
    state.next = () async {
      final foreground = TaskStorageLease();
      await foreground.acquire();
      var created = false;
      try {
        expect(
          await runBackgroundSync(
            repositoryFactory: (lease) {
              created = true;
              return _WorkerRepository(lease);
            },
          ),
          isFalse,
        );
        expect(created, isFalse);
      } finally {
        foreground.release();
      }

      state.next = () async {};
    };
  };
  scenarios['1'] = (state) async {
    state.next = () async {
      late _WorkerRepository repository;
      state.next = () async {
        expect(
          await runBackgroundSync(
            repositoryFactory: (lease) =>
                repository = _WorkerRepository(lease)..linked = false,
          ),
          isTrue,
        );
        expect(repository.closed, isTrue);
        expect(repository.pulledList, isNull);
        state.next = () async {
          final lease = TaskStorageLease();
          state.next = () async {
            expect(await lease.acquire(wait: false), isTrue);
            lease.release();
          };
        };
      };
    };
  };
  scenarios['2'] = (state) async {
    state.next = () async {
      late _WorkerRepository repository;
      state.next = () async {
        expect(
          await runBackgroundSync(
            repositoryFactory: (lease) => repository = _WorkerRepository(lease)
              ..failure = const AccountException(
                AccountFailure.interactionRequired,
                'Reconnect',
              ),
          ),
          isTrue,
        );
        expect(repository.closed, isTrue);
      };
    };
  };

  scenarios['3'] = (state) async {
    late _WorkerRepository repository;
    final calls = <MethodCall>[];
    const channel = MethodChannel('home_widget');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    state.next = () async {
      final result = await runBackgroundSync(
        repositoryFactory: (lease) => repository = _WorkerRepository(lease),
      );
      state.next = () async {
        expect(result, isTrue);
        expect(repository.refreshed, isTrue);
        expect(repository.pulledList, 'list-1');
        expect(repository.closed, isTrue);
        expect(calls.map((call) => call.method), [
          'saveWidgetData',
          'updateWidget',
        ]);
        expect(calls.first.arguments['data'], contains('Groceries'));
        expect(calls.first.arguments['data'], contains('list-1'));
      };
    };
  };
  return scenarios;
}
