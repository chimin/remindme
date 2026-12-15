import '../utils/log.dart';
import 'google_account_provider.dart';
import 'tasks_repository.dart';

/// Orchestrates sync between the local Hive cache and Google Tasks.
///
/// Pushes pending local changes to the remote API first, then pulls remote
/// changes into the cache using last-write-wins conflict resolution.
class SyncService {
  SyncService(this._repository);

  final TasksRepository _repository;
  final Map<String, Future<void>> _inFlight = {};

  /// Performs a full push (local -> remote) then pull (remote -> local) sync
  /// for the currently selected tasklist.
  Future<void> sync({String? tasklistId}) async {
    final id = tasklistId ?? _repository.selectedTasklistId;
    if (id == null) return;
    await _runSync(tasklistId: id);
  }

  /// Sync triggered on sign-in: pushes pending local changes then pulls remote
  /// state. The UI can keep displaying its saved snapshot during this work.
  Future<void> syncOnSignIn() async {
    await sync();
  }

  Future<void> _runSync({String? tasklistId}) {
    final id = tasklistId ?? _repository.selectedTasklistId;
    if (id == null) return Future.value();
    return _inFlight.putIfAbsent(id, () {
      return _performSync(id).whenComplete(() {
        _inFlight.remove(id);
      });
    });
  }

  Future<void> _performSync(String id) async {
    // --- Push: local dirty changes -> remote ---
    final entries = await _repository.getCacheEntries(id);
    Object? pushError;
    for (final entry in entries) {
      if (!entry.dirty) continue;
      try {
        if (entry.id == null) {
          // Pending local create.
          await _repository.pushCreate(id, entry);
        } else if (entry.isDeleted) {
          await _repository.pushDelete(id, entry);
        } else {
          await _repository.pushUpdate(id, entry);
        }
      } catch (e, st) {
        if (e is AccountException &&
            (e.reason == AccountFailure.interactionRequired ||
                e.reason == AccountFailure.mismatch)) {
          rethrow;
        }
        pushError ??= e;
        logError('Failed to push ${entry.localId ?? entry.id}', e, st);
        // Entry stays dirty for the next sync attempt.
      }
    }

    // --- Pull: remote -> local (last-write-wins merge) ---
    await _repository.pullFromRemote(id);
    if (pushError != null) throw pushError;
    _repository.markSynchronized();
  }
}
