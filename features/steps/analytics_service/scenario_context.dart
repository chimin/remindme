// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/tasks/v1.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:remindme/main.dart';
import 'package:remindme/models/widget_color_config.dart';
import 'package:remindme/screens/task_home_screen.dart';
import 'package:remindme/services/analytics_service.dart';
import 'package:remindme/services/reminder_service.dart';
import 'package:remindme/services/tasks_repository.dart';

import '../../../test/screens/golden_test_helper.dart';
import '../scenario_runner.dart';

Map<String, Object?> _event(String name, [Map<String, Object>? parameters]) => {
  'name': name,
  'parameters': parameters,
};

class _FakeAnalyticsBackend implements AnalyticsBackend {
  int initCalls = 0;
  final collectionStates = <bool>[];
  final events = <Map<String, Object?>>[];
  final screenViews = <String>[];
  final userProperties = <String, String?>{};
  Completer<void>? initCompleter;
  bool failInit = false;
  bool failLog = false;

  @override
  Future<void> initialize() async {
    initCalls++;
    if (initCompleter != null) await initCompleter!.future;
    if (failInit) throw StateError('Missing google-services.json');
  }

  @override
  Future<void> setCollectionEnabled(bool enabled) async {
    collectionStates.add(enabled);
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    if (failLog) throw StateError('Backend error');
    events.add(
      _event(name, parameters == null ? null : Map<String, Object>.of(parameters)),
    );
  }

  @override
  Future<void> logScreenView(String screenName) async {
    if (failLog) throw StateError('Backend error');
    screenViews.add(screenName);
  }

  @override
  Future<void> setUserProperty({
    required String name,
    required String? value,
  }) async {
    if (failLog) throw StateError('Backend error');
    userProperties[name] = value;
  }
}

class _InteractiveTasksRepository extends MockTasksRepository {
  int _nextId = 100;

  @override
  Future<Task> createTask(
    String tasklistId, {
    required String title,
    String? notes,
    DateTime? due,
  }) async {
    final task = Task(
      id: 'created-${_nextId++}',
      title: title,
      notes: notes,
      due: due?.toIso8601String(),
      status: 'needsAction',
    );
    mockTasks.add(task);
    notifyListeners();
    return task;
  }

  @override
  Future<Task> updateTask(
    String tasklistId,
    String taskId, {
    String? title,
    String? notes,
    bool? completed,
    DateTime? due,
  }) async {
    final idx = mockTasks.indexWhere((t) => t.id == taskId);
    final updated = Task(
      id: taskId,
      title: title ?? mockTasks[idx].title,
      notes: notes ?? mockTasks[idx].notes,
      status: (completed ?? false) ? 'completed' : 'needsAction',
      due: due?.toIso8601String(),
    );
    mockTasks[idx] = updated;
    notifyListeners();
    return updated;
  }

  @override
  Future<Task> completeTask(
    String tasklistId,
    String taskId,
    bool completed,
  ) async {
    final idx = mockTasks.indexWhere((t) => t.id == taskId);
    final existing = mockTasks[idx];
    final updated = Task(
      id: existing.id,
      title: existing.title,
      notes: existing.notes,
      due: existing.due,
      status: completed ? 'completed' : 'needsAction',
    );
    mockTasks[idx] = updated;
    notifyListeners();
    return updated;
  }

  @override
  Future<void> deleteTask(String tasklistId, String taskId) async {
    mockTasks.removeWhere((t) => t.id == taskId);
    notifyListeners();
  }

  @override
  Future<void> saveReminderSettings(ReminderSettings settings) async {
    await settings.save();
  }
}

ScenarioCases defineScenarios() {
  final scenarios = <String, ScenarioFactory>{};

  setUp(() {
    AnalyticsService.resetInstance();
  });

  tearDown(() {
    AnalyticsService.resetInstance();
  });

  scenarios['0'] = (state) async {
    final backend = _FakeAnalyticsBackend();
    final service = AnalyticsService(backend: backend, enabled: false);
    state.next = () async {
      await service.initialize();
      state.next = () async {
        expect(service.isEnabled, isFalse);
        expect(service.isReady, isFalse);
        expect(backend.initCalls, 0);
        expect(backend.collectionStates, isEmpty);
      };
    };
  };

  scenarios['1'] = (state) async {
    final backend = _FakeAnalyticsBackend();
    final service = AnalyticsService(backend: backend, enabled: true);
    state.next = () async {
      await service.initialize();
      await service.initialize();
      state.next = () async {
        expect(service.isEnabled, isTrue);
        expect(service.isReady, isTrue);
        expect(backend.initCalls, 1);
        expect(backend.collectionStates, [true]);
      };
    };
  };

  scenarios['2'] = (state) async {
    final tester = state.tester!;
    final backend = _FakeAnalyticsBackend()..failInit = true;
    final service = AnalyticsService(backend: backend, enabled: true);
    state.next = () async {
      await service.initialize();
      service.logTaskListSwitch();
      await tester.pump();
      state.next = () async {
        expect(service.isReady, isFalse);
        expect(backend.events, isEmpty);
      };
    };
  };

  scenarios['3'] = (state) async {
    final tester = state.tester!;
    final completer = Completer<void>();
    final backend = _FakeAnalyticsBackend()..initCompleter = completer;
    final service = AnalyticsService(backend: backend, enabled: true);
    final initFuture = service.initialize();
    state.next = () async {
      service.logScreenView('task_home_screen');
      service.logWidgetLaunch(action: 'open_home');
      expect(backend.screenViews, isEmpty);
      expect(backend.events, isEmpty);
      completer.complete();
      await initFuture;
      await tester.pump();
      state.next = () async {
        expect(backend.screenViews, ['task_home_screen']);
        expect(backend.events, [
          _event('widget_launch', {'action': 'open_home'}),
        ]);
      };
    };
  };

  scenarios['4'] = (state) async {
    final tester = state.tester!;
    final backend = _FakeAnalyticsBackend();
    final service = AnalyticsService(backend: backend, enabled: true);
    await service.initialize();
    state.next = () async {
      service.logScreenView('task_home_screen');
      service.logLogin();
      service.logSignInReconnect();
      service.logSignOut(source: 'home');
      service.logTaskCreate(
        hasNotes: true,
        hasDueDate: true,
        repeatFrequency: 'weekly',
        source: 'app',
      );
      service.logTaskUpdate(
        hasNotes: false,
        hasDueDate: false,
        repeatFrequency: null,
        markedCompleted: true,
      );
      service.logTaskCompletionChanged(
        completed: true,
        source: 'list_checkbox',
        isRepeating: true,
      );
      service.logTaskCompletionChanged(
        completed: false,
        source: 'edit_screen',
        isRepeating: false,
      );
      service.logTaskDelete(source: 'swipe');
      service.logCompletedTasksClear(count: 4);
      service.logTaskListSwitch();
      service.logTaskGroupToggle(category: 'overdue', collapsed: true);
      service.logManualRefresh(source: 'pull_to_refresh');
      service.logReminderSettingsSave(
        const ReminderSettings(enabled: false, hour: 9, minute: 30),
      );
      service.logReminderNotificationOpen();
      service.logWidgetLaunch(action: 'edit_task');
      service.logWidgetAppearanceSave(const WidgetColorConfig());
      service.logWidgetAppearanceSave(
        const WidgetColorConfig(backgroundAlpha: 128, textColor: 0xFF000000),
      );
      service.logWidgetAppearanceReset();
      await tester.pump();
      state.next = () async {
        expect(backend.screenViews, ['task_home_screen']);
        expect(backend.userProperties, {'daily_reminders_enabled': 'false'});
        expect(backend.events, [
          _event('login', {'method': 'google'}),
          _event('sign_in_reconnect'),
          _event('sign_out', {'source': 'home'}),
          _event('task_create', {
            'has_notes': 'true',
            'has_due_date': 'true',
            'repeat_frequency': 'weekly',
            'source': 'app',
          }),
          _event('task_update', {
            'has_notes': 'false',
            'has_due_date': 'false',
            'repeat_frequency': 'none',
            'marked_completed': 'true',
          }),
          _event('task_complete', {
            'source': 'list_checkbox',
            'is_repeating': 'true',
          }),
          _event('task_reopen', {
            'source': 'edit_screen',
            'is_repeating': 'false',
          }),
          _event('task_delete', {'source': 'swipe'}),
          _event('completed_tasks_clear', {'count': 4}),
          _event('task_list_switch'),
          _event('task_group_toggle', {
            'category': 'overdue',
            'collapsed': 'true',
          }),
          _event('tasks_manual_refresh', {'source': 'pull_to_refresh'}),
          _event('reminder_settings_save', {'enabled': 'false', 'hour': 9}),
          _event('reminder_notification_open'),
          _event('widget_launch', {'action': 'edit_task'}),
          _event('widget_appearance_save', {
            'is_default': 'true',
            'opacity_percent': 95,
          }),
          _event('widget_appearance_save', {
            'is_default': 'false',
            'opacity_percent': 50,
          }),
          _event('widget_appearance_reset'),
        ]);
      };
    };
  };

  scenarios['5'] = (state) async {
    final tester = state.tester!;
    final backend = _FakeAnalyticsBackend()..failLog = true;
    final service = AnalyticsService(backend: backend, enabled: true);
    await service.initialize();
    state.next = () async {
      service.logTaskListSwitch();
      service.logScreenView('task_home_screen');
      await tester.pump();
      state.next = () async {
        expect(backend.events, isEmpty);
        expect(backend.screenViews, isEmpty);
      };
    };
  };

  scenarios['6'] = (state) async {
    final tester = state.tester!;
    final backend = _FakeAnalyticsBackend();
    final service = AnalyticsService(backend: backend, enabled: false);
    state.next = () async {
      service.logTaskListSwitch();
      service.logScreenView('task_home_screen');
      await tester.pump();
      state.next = () async {
        expect(backend.events, isEmpty);
        expect(backend.screenViews, isEmpty);
      };
    };
  };

  scenarios['7'] = (state) async {
    final tester = state.tester!;
    final backend = _FakeAnalyticsBackend();
    final service = AnalyticsService(backend: backend, enabled: true);
    await service.initialize();
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navKey,
        navigatorObservers: [service.createRouteObserver()],
        home: const Scaffold(body: Text('Home')),
      ),
    );
    await tester.pumpAndSettle();
    backend.screenViews.clear();
    state.next = () async {
      unawaited(
        navKey.currentState!.push(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: 'task_edit_screen'),
            builder: (_) => const Scaffold(body: Text('Edit')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      unawaited(
        navKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Unnamed')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      navKey.currentState!.pop();
      await tester.pumpAndSettle();
      state.next = () async {
        expect(backend.screenViews, ['task_edit_screen', 'task_edit_screen']);
      };
    };
  };

  scenarios['8'] = (state) async {
    final tester = state.tester!;
    SharedPreferences.setMockInitialValues({});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('home_widget'),
      (_) async => null,
    );
    final backend = _FakeAnalyticsBackend();
    final service = AnalyticsService(backend: backend, enabled: true);
    await service.initialize();
    AnalyticsService.instance = service;

    final repo = _InteractiveTasksRepository()
      ..taskLists.addAll([
        TaskList(id: 'list-1', title: 'Tasks'),
        TaskList(id: 'list-2', title: 'Work'),
      ])
      ..mockTasks.add(
        Task(id: 't1', title: 'Pay rent', status: 'needsAction'),
      )
      ..signInMock(tasklistId: 'list-1');
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<TasksRepository>.value(
        value: repo,
        child: MaterialApp(
          theme: createAppTheme(),
          navigatorObservers: [service.createRouteObserver()],
          home: const TaskHomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    state.next = () async {
      // Toggle checkbox completion.
      await tester.tap(find.byType(Checkbox).first);
      await tester.pumpAndSettle();

      // Switch task list.
      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Work'));
      await tester.pumpAndSettle();

      // Open and save reminder settings.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reminder settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      // Open and reset + save widget appearance.
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Widget appearance'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save appearance'));
      await tester.pumpAndSettle();

      // Create a new task from FAB.
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('task_title')),
        'Private title',
      );
      await tester.enterText(
        find.byKey(const ValueKey('task_notes')),
        'Private note',
      );
      await tester.tap(find.byTooltip('Save task'));
      await tester.pumpAndSettle();

      state.next = () async {
        expect(backend.screenViews, contains('task_home_screen'));
        expect(backend.screenViews, contains('reminder_settings_dialog'));
        expect(backend.screenViews, contains('widget_color_config_dialog'));
        expect(backend.screenViews, contains('task_edit_screen'));
        expect(
          backend.events,
          containsAll([
            _event('task_complete', {
              'source': 'list_checkbox',
              'is_repeating': 'false',
            }),
            _event('task_list_switch'),
            _event('reminder_settings_save', {'enabled': 'true', 'hour': 8}),
            _event('widget_appearance_reset'),
            _event('widget_appearance_save', {
              'is_default': 'true',
              'opacity_percent': 95,
            }),
            _event('task_create', {
              'has_notes': 'true',
              'has_due_date': 'false',
              'repeat_frequency': 'none',
              'source': 'app',
            }),
          ]),
        );
        // Confirm no PII/task content appears in any logged parameter.
        final serialized = backend.events.toString();
        expect(serialized, isNot(contains('Private title')));
        expect(serialized, isNot(contains('Private note')));
        expect(serialized, isNot(contains('Pay rent')));
      };
    };
  };

  scenarios['9'] = (state) async {
    final tester = state.tester!;
    SharedPreferences.setMockInitialValues({});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('home_widget'),
      (call) async {
        if (call.method == 'initiallyLaunchedFromHomeWidget') {
          return 'remindme://task/add';
        }
        return null;
      },
    );
    tester.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('home_widget/updates'),
      MockStreamHandler.inline(onListen: (_, events) {}),
    );
    final backend = _FakeAnalyticsBackend();
    final service = AnalyticsService(backend: backend, enabled: true);
    await service.initialize();
    AnalyticsService.instance = service;

    final repo = _InteractiveTasksRepository()
      ..initialized = true
      ..taskLists.add(TaskList(id: 'list-1', title: 'Tasks'))
      ..signInMock(tasklistId: 'list-1');
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      ChangeNotifierProvider<TasksRepository>.value(
        value: repo,
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();
    state.next = () async {
      await tester.enterText(
        find.byKey(const ValueKey('task_title')),
        'Widget task',
      );
      await tester.tap(find.byTooltip('Save task'));
      await tester.pumpAndSettle();
      state.next = () async {
        expect(
          backend.events,
          containsAll([
            _event('widget_launch', {'action': 'add_task'}),
            _event('task_create', {
              'has_notes': 'false',
              'has_due_date': 'false',
              'repeat_frequency': 'none',
              'source': 'widget',
            }),
          ]),
        );
      };
    };
  };

  return scenarios;
}
