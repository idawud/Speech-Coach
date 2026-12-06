import 'dart:async';

import 'chat_records.dart';

/// Saved conversations.
abstract interface class ChatRepository {
  /// Saves a new session with its turns, in order; returns its id. Any
  /// [ChatSessionRecord.id] passed in is ignored.
  Future<int> saveSession(ChatSessionRecord record, List<ChatTurnRecord> turns);

  /// The newest [limit] sessions, newest first.
  Future<List<ChatSessionRecord>> sessions({int limit = 50});

  /// The session [id], or null.
  Future<ChatSessionRecord?> session(int id);

  /// The turns of session [id], in order; empty when unknown.
  Future<List<ChatTurnRecord>> turns(int id);

  /// Removes a session and its turns; nothing when unknown.
  Future<void> deleteSession(int id);

  /// Removes every session and turn.
  Future<void> deleteAll();

  /// Replaces everything with [sessions], oldest first, in one step: if it fails,
  /// nothing changes. Ids are assigned afresh (ids passed in are ignored).
  Future<void> replaceAll(
    List<(ChatSessionRecord, List<ChatTurnRecord>)> sessions,
  );

  /// Ticks after every write. Broadcast.
  Stream<void> get changes;

  /// Releases the store. It must not be used afterwards.
  Future<void> close();
}

/// [ChatRepository] in memory (tests and fakes).
class InMemoryChatRepository implements ChatRepository {
  final Map<int, (ChatSessionRecord, List<ChatTurnRecord>)> _sessions = {};
  final _changes = StreamController<void>.broadcast();
  int _lastId = 0;

  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<int> saveSession(
    ChatSessionRecord record,
    List<ChatTurnRecord> turns,
  ) async {
    final id = ++_lastId;
    _sessions[id] = (record.copyWith(id: id), List.unmodifiable(turns));
    _changed();
    return id;
  }

  @override
  Future<List<ChatSessionRecord>> sessions({int limit = 50}) async {
    final all = [for (final (record, _) in _sessions.values) record]
      ..sort((a, b) {
        final byTime = b.startedAt.compareTo(a.startedAt);
        return byTime != 0 ? byTime : b.id!.compareTo(a.id!);
      });
    return all.take(limit).toList();
  }

  @override
  Future<ChatSessionRecord?> session(int id) async => _sessions[id]?.$1;

  @override
  Future<List<ChatTurnRecord>> turns(int id) async =>
      _sessions[id]?.$2 ?? const [];

  @override
  Future<void> deleteSession(int id) async {
    if (_sessions.remove(id) != null) _changed();
  }

  @override
  Future<void> deleteAll() async {
    _sessions.clear();
    _changed();
  }

  @override
  Future<void> replaceAll(
    List<(ChatSessionRecord, List<ChatTurnRecord>)> sessions,
  ) async {
    final next = <int, (ChatSessionRecord, List<ChatTurnRecord>)>{};
    var id = 0;
    for (final (record, turns) in sessions) {
      id++;
      next[id] = (record.copyWith(id: id), List.unmodifiable(turns));
    }
    _sessions
      ..clear()
      ..addAll(next);
    _lastId = id;
    _changed();
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<void> close() => _changes.close();
}
