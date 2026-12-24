import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, kReleaseMode, visibleForTesting;
import 'package:flutter/widgets.dart';

import '../config.dart';
import '../models/widget_color_config.dart';
import '../utils/log.dart';
import 'reminder_service.dart';

abstract interface class AnalyticsBackend {
  Future<void> initialize();
  Future<void> setCollectionEnabled(bool enabled);
  Future<void> logEvent(String name, {Map<String, Object>? parameters});
  Future<void> logScreenView(String screenName);
  Future<void> setUserProperty({required String name, required String? value});
}

class FirebaseAnalyticsBackend implements AnalyticsBackend {
  FirebaseAnalytics? _analytics;

  @override
  Future<void> initialize() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    _analytics = FirebaseAnalytics.instance;
  }

  @override
  Future<void> setCollectionEnabled(bool enabled) async {
    await _analytics?.setAnalyticsCollectionEnabled(enabled);
  }

  @override
  Future<void> logEvent(String name, {Map<String, Object>? parameters}) async {
    await _analytics?.logEvent(name: name, parameters: parameters);
  }

  @override
  Future<void> logScreenView(String screenName) async {
    await _analytics?.logScreenView(screenName: screenName);
  }

  @override
  Future<void> setUserProperty({
    required String name,
    required String? value,
  }) async {
    await _analytics?.setUserProperty(name: name, value: value);
  }
}

/// Privacy-preserving feature usage analytics backed by Firebase Analytics.
///
/// Degrades to a no-op outside Android release builds (unless overridden with
/// `ENABLE_ANALYTICS=true`) or when Firebase configuration is absent.
class AnalyticsService {
  AnalyticsService({AnalyticsBackend? backend, bool? enabled})
    : _backend = backend ?? FirebaseAnalyticsBackend(),
      _enabled =
          enabled ??
          (!kIsWeb &&
              Platform.isAndroid &&
              (kReleaseMode || kEnableAnalytics));

  static AnalyticsService instance = AnalyticsService();

  @visibleForTesting
  static void resetInstance() {
    instance = AnalyticsService();
  }

  final AnalyticsBackend _backend;
  final bool _enabled;
  bool _ready = false;
  Future<void>? _initializing;

  bool get isEnabled => _enabled;
  bool get isReady => _ready;

  Future<void> initialize() {
    if (!_enabled || _ready) return Future.value();
    return _initializing ??= _initialize().whenComplete(() {
      _initializing = null;
    });
  }

  Future<void> _initialize() async {
    try {
      await _backend.initialize();
      await _backend.setCollectionEnabled(true);
      _ready = true;
    } catch (error, stack) {
      logError('Analytics disabled; initialization failed', error, stack);
    }
  }

  NavigatorObserver createRouteObserver() => _AnalyticsRouteObserver(this);

  void _dispatch(Future<void> Function() action) {
    if (!_enabled) return;
    if (_ready) {
      unawaited(_runSafely(action));
      return;
    }
    final pending = _initializing;
    if (pending != null) {
      unawaited(
        pending.then((_) {
          if (_ready) return _runSafely(action);
        }),
      );
    }
  }

  Future<void> _runSafely(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stack) {
      logError('Analytics call failed', error, stack);
    }
  }

  void _log(String name, [Map<String, Object>? parameters]) {
    _dispatch(() => _backend.logEvent(name, parameters: parameters));
  }

  static String _flag(bool value) => value ? 'true' : 'false';

  void logScreenView(String screenName) {
    if (screenName.isEmpty) return;
    _dispatch(() => _backend.logScreenView(screenName));
  }

  void logLogin() {
    _log('login', const {'method': 'google'});
  }

  void logSignInReconnect() {
    _log('sign_in_reconnect');
  }

  void logSignOut({required String source}) {
    _log('sign_out', {'source': source});
  }

  void logTaskCreate({
    required bool hasNotes,
    required bool hasDueDate,
    String? repeatFrequency,
    String source = 'app',
  }) {
    _log('task_create', {
      'has_notes': _flag(hasNotes),
      'has_due_date': _flag(hasDueDate),
      'repeat_frequency': repeatFrequency ?? 'none',
      'source': source,
    });
  }

  void logTaskUpdate({
    required bool hasNotes,
    required bool hasDueDate,
    String? repeatFrequency,
    required bool markedCompleted,
  }) {
    _log('task_update', {
      'has_notes': _flag(hasNotes),
      'has_due_date': _flag(hasDueDate),
      'repeat_frequency': repeatFrequency ?? 'none',
      'marked_completed': _flag(markedCompleted),
    });
  }

  void logTaskCompletionChanged({
    required bool completed,
    required String source,
    required bool isRepeating,
  }) {
    _log(completed ? 'task_complete' : 'task_reopen', {
      'source': source,
      'is_repeating': _flag(isRepeating),
    });
  }

  void logTaskDelete({required String source}) {
    _log('task_delete', {'source': source});
  }

  void logCompletedTasksClear({required int count}) {
    _log('completed_tasks_clear', {'count': count});
  }

  void logTaskListSwitch() {
    _log('task_list_switch');
  }

  void logTaskGroupToggle({required String category, required bool collapsed}) {
    _log('task_group_toggle', {
      'category': category,
      'collapsed': _flag(collapsed),
    });
  }

  void logManualRefresh({required String source}) {
    _log('tasks_manual_refresh', {'source': source});
  }

  void logReminderSettingsSave(ReminderSettings settings) {
    final enabled = _flag(settings.enabled);
    _log('reminder_settings_save', {
      'enabled': enabled,
      'hour': settings.hour,
    });
    _dispatch(
      () => _backend.setUserProperty(
        name: 'daily_reminders_enabled',
        value: enabled,
      ),
    );
  }

  void logReminderNotificationOpen() {
    _log('reminder_notification_open');
  }

  void logWidgetLaunch({required String action}) {
    _log('widget_launch', {'action': action});
  }

  void logWidgetAppearanceSave(WidgetColorConfig config) {
    const defaults = WidgetColorConfig();
    final isDefault =
        config.textColor == defaults.textColor &&
        config.backgroundColor == defaults.backgroundColor &&
        config.backgroundAlpha == defaults.backgroundAlpha &&
        config.overdueColor == defaults.overdueColor;
    final opacityPercent = (config.backgroundAlpha / 255 * 100).round();
    _log('widget_appearance_save', {
      'is_default': _flag(isDefault),
      'opacity_percent': opacityPercent,
    });
  }

  void logWidgetAppearanceReset() {
    _log('widget_appearance_reset');
  }
}

class _AnalyticsRouteObserver extends NavigatorObserver {
  _AnalyticsRouteObserver(this._service);

  final AnalyticsService _service;

  void _record(Route<dynamic>? route) {
    if (route is! ModalRoute) return;
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) {
      _service.logScreenView(name);
    }
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _record(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _record(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _record(previousRoute);
  }
}
