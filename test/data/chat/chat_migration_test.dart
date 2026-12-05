import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_database.dart';
import 'package:speech_coach/data/chat/drift_chat_repository.dart';

import '../schemas/chat/generated/schema.g.dart';
import 'chat_samples.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('every schema version has a dumped schema and an upgrade step', () {
    const current = ChatDatabase.currentSchemaVersion;
    for (var v = 1; v <= current; v++) {
      expect(
        File('test/data/schemas/chat/drift_schema_v$v.json').existsSync(),
        isTrue,
        reason: 'run test/data/schemas/chat/regenerate.sh for v$v',
      );
      if (v > 1) expect(ChatDatabase.migrations, contains(v));
    }
    expect(GeneratedHelper.versions.last, current);
  });

  test('a fresh database matches the dumped schema', () async {
    final schema = await verifier.schemaAt(1);
    final db = ChatDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 1);
    await db.close();
  });

  test('upgrades from every older version validate', () async {
    for (final from in GeneratedHelper.versions) {
      if (from == ChatDatabase.currentSchemaVersion) continue;
      final schema = await verifier.schemaAt(from);
      final db = ChatDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, ChatDatabase.currentSchemaVersion);
      await db.close();
    }
  });

  test('a database from a newer app version is refused', () async {
    final raw = NativeDatabase.memory(
      setup: (db) => db.execute('PRAGMA user_version = 99'),
    );
    final db = ChatDatabase(raw);
    await expectLater(db.customSelect('SELECT 1').get(), throwsA(anything));
    await db.close();
  });

  test('data survives closing and reopening the app store', () async {
    final dir = await Directory.systemTemp.createTemp('chat_db');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/support/chat.sqlite');
    Future<Directory> support() async => file.parent;

    final repo = DriftChatRepository.open(directoryProvider: support);
    // Nothing is created until the store is used.
    expect(file.existsSync(), isFalse);
    final id = await repo.saveSession(sampleSession(), sampleTurns);
    await repo.close();
    expect(file.existsSync(), isTrue);

    final reopened = DriftChatRepository.open(directoryProvider: support);
    expect(await reopened.session(id), sampleSession().copyWith(id: id));
    expect(await reopened.turns(id), sampleTurns);
    final version = await reopened.database
        .customSelect('PRAGMA user_version')
        .getSingle();
    expect(version.data.values.single, ChatDatabase.currentSchemaVersion);
    await reopened.close();
  });

  test('a store that was never used closes without opening a file', () async {
    var asked = false;
    final repo = DriftChatRepository.open(
      directoryProvider: () async {
        asked = true;
        return Directory.systemTemp;
      },
    );
    await repo.close();
    expect(asked, isFalse);
  });

  test('a database file can be opened directly', () async {
    final dir = await Directory.systemTemp.createTemp('chat_db_file');
    addTearDown(() => dir.delete(recursive: true));
    final repo = DriftChatRepository(
      ChatDatabase.file(File('${dir.path}/chat.sqlite')),
    );
    expect(await repo.sessions(), isEmpty);
    await repo.close();
  });
}
