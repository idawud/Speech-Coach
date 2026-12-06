import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'chat_database.dart';
import 'chat_records.dart';
import 'chat_repository.dart';

/// [ChatRepository] on SQLite (drift).
class DriftChatRepository implements ChatRepository {
  /// Wraps a [ChatDatabase].
  DriftChatRepository(this._db);

  /// A fresh in-memory store (tests).
  DriftChatRepository.inMemory() : _db = ChatDatabase.inMemory();

  /// The app's store at `<application support>/chat.sqlite`. The file is opened on
  /// first use, so creating the repository costs nothing.
  factory DriftChatRepository.open({
    Future<Directory> Function()? directoryProvider,
  }) => DriftChatRepository(
    ChatDatabase(
      LazyDatabase(() async {
        final dir =
            await (directoryProvider ?? getApplicationSupportDirectory)();
        await dir.create(recursive: true);
        return NativeDatabase.createInBackground(
          File(p.join(dir.path, fileName)),
        );
      }),
    ),
  );

  /// Database file name used by [DriftChatRepository.open].
  static const String fileName = 'chat.sqlite';

  final ChatDatabase _db;
  final _changes = StreamController<void>.broadcast();

  /// The underlying database (tests and migrations).
  ChatDatabase get database => _db;

  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  @override
  Future<int> saveSession(
    ChatSessionRecord record,
    List<ChatTurnRecord> turns,
  ) async {
    final id = await _db.transaction(() => _insert(record, turns));
    _changed();
    return id;
  }

  Future<int> _insert(
    ChatSessionRecord record,
    List<ChatTurnRecord> turns,
  ) async {
    final id = await _db
        .into(_db.chatSessions)
        .insert(
          ChatSessionsCompanion.insert(
            startedAt: record.startedAt,
            endedAt: record.endedAt,
            topicId: Value(record.topicId),
            topicTitle: record.topicTitle,
            persona: record.persona,
            mode: record.mode,
            llmModelId: Value(record.llmModelId),
            asrModelId: record.asrModelId,
            metricsJson: record.metricsJson,
            flagsJson: Value(record.flagsJson),
            analysisVersion: record.analysisVersion,
          ),
        );
    await _db.batch((batch) {
      batch.insertAll(_db.chatTurns, [
        for (final (i, turn) in turns.indexed)
          ChatTurnsCompanion.insert(
            sessionId: id,
            idx: i,
            role: turn.role,
            body: turn.body,
            offsetMs: turn.offsetMs,
            durationMs: turn.durationMs,
            regionsJson: Value(turn.regionsJson),
            metricsJson: Value(turn.metricsJson),
          ),
      ]);
    });
    return id;
  }

  @override
  Future<void> replaceAll(
    List<(ChatSessionRecord, List<ChatTurnRecord>)> sessions,
  ) async {
    await _db.transaction(() async {
      await _db.delete(_db.chatTurns).go();
      await _db.delete(_db.chatSessions).go();
      for (final (record, turns) in sessions) {
        await _insert(record, turns);
      }
    });
    _changed();
  }

  @override
  Future<List<ChatSessionRecord>> sessions({int limit = 50}) async {
    final query = _db.select(_db.chatSessions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.startedAt),
        (t) => OrderingTerm.desc(t.id),
      ])
      ..limit(limit);
    return [for (final row in await query.get()) _session(row)];
  }

  @override
  Future<ChatSessionRecord?> session(int id) async {
    final row = await (_db.select(
      _db.chatSessions,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _session(row);
  }

  @override
  Future<List<ChatTurnRecord>> turns(int id) async {
    final query = _db.select(_db.chatTurns)
      ..where((t) => t.sessionId.equals(id))
      ..orderBy([(t) => OrderingTerm.asc(t.idx)]);
    return [
      for (final row in await query.get())
        ChatTurnRecord(
          role: row.role,
          body: row.body,
          offsetMs: row.offsetMs,
          durationMs: row.durationMs,
          regionsJson: row.regionsJson,
          metricsJson: row.metricsJson,
        ),
    ];
  }

  @override
  Future<void> deleteSession(int id) async {
    // The turns go with it (foreign key cascade).
    final deleted = await (_db.delete(
      _db.chatSessions,
    )..where((t) => t.id.equals(id))).go();
    if (deleted > 0) _changed();
  }

  @override
  Future<void> deleteAll() async {
    await _db.transaction(() async {
      await _db.delete(_db.chatTurns).go();
      await _db.delete(_db.chatSessions).go();
    });
    _changed();
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<void> close() async {
    await _changes.close();
    await _db.close();
  }

  static ChatSessionRecord _session(ChatSessionRow row) => ChatSessionRecord(
    id: row.id,
    startedAt: row.startedAt,
    endedAt: row.endedAt,
    topicId: row.topicId,
    topicTitle: row.topicTitle,
    persona: row.persona,
    mode: row.mode,
    llmModelId: row.llmModelId,
    asrModelId: row.asrModelId,
    metricsJson: row.metricsJson,
    flagsJson: row.flagsJson,
    analysisVersion: row.analysisVersion,
  );
}
