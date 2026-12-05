import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

import '../../engine/chat/llm/conversation_model.dart';
import '../progress/codecs.dart';
import 'chat_records.dart';

part 'chat_database.g.dart';

/// One conversation (`ChatSessionRecord`).
@DataClassName('ChatSessionRow')
@TableIndex(name: 'chat_sessions_started', columns: {#startedAt})
class ChatSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get startedAt => integer().map(const DateTimeCodec())();
  IntColumn get endedAt => integer().map(const DateTimeCodec())();
  TextColumn get topicId => text().nullable()();
  TextColumn get topicTitle => text()();
  TextColumn get persona => textEnum<Persona>()();
  TextColumn get mode => textEnum<ChatMode>()();
  TextColumn get llmModelId => text().nullable()();
  TextColumn get asrModelId => text()();
  TextColumn get metricsJson => text()();
  TextColumn get flagsJson => text().nullable()();
  IntColumn get analysisVersion => integer()();
}

/// The turns of a conversation (`ChatTurnRecord`).
@DataClassName('ChatTurnRow')
@TableIndex(name: 'chat_turns_session', columns: {#sessionId, #idx})
class ChatTurns extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId =>
      integer().references(ChatSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get idx => integer()();
  TextColumn get role => textEnum<ChatRole>()();
  TextColumn get body => text()();
  IntColumn get offsetMs => integer()();
  IntColumn get durationMs => integer()();
  TextColumn get regionsJson => text().nullable()();
  TextColumn get metricsJson => text().nullable()();
}

/// The Chat database (SQLite through drift), separate from progress.
///
/// Schema history. To change the schema: bump [currentSchemaVersion], add a step to
/// [migrations], then run test/data/schemas/chat/regenerate.sh and add a migration
/// test.
///
/// - v1: chat_sessions, chat_turns.
@DriftDatabase(tables: [ChatSessions, ChatTurns])
class ChatDatabase extends _$ChatDatabase {
  /// Opens a database on [executor].
  ChatDatabase(super.executor);

  /// A fresh in-memory database (tests).
  ChatDatabase.inMemory() : super(NativeDatabase.memory());

  /// A database stored in [file], with queries run on a background isolate.
  ChatDatabase.file(File file) : super(NativeDatabase.createInBackground(file));

  /// Current schema version. See the class doc for the history.
  static const int currentSchemaVersion = 1;

  /// Upgrade steps: `migrations[v]` upgrades a database from `v - 1` to `v`.
  /// Must have an entry for every version from 2 to [currentSchemaVersion].
  static final Map<int, Future<void> Function(Migrator m, ChatDatabase db)>
  migrations = {};

  @override
  int get schemaVersion => currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from > to) {
        throw UnsupportedError(
          'Chat database v$from is newer than this app (v$to).',
        );
      }
      for (var v = from + 1; v <= to; v++) {
        final step = migrations[v];
        if (step == null) {
          throw StateError('No migration from v${v - 1} to v$v');
        }
        await step(m, this);
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
