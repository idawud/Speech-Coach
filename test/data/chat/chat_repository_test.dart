import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/data/chat/chat_repository.dart';
import 'package:speech_coach/data/chat/drift_chat_repository.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';

import 'chat_samples.dart';

/// The behaviour every [ChatRepository] must have.
void _runContract(String name, ChatRepository Function() create) {
  group(name, () {
    late ChatRepository repo;

    setUp(() => repo = create());
    tearDown(() => repo.close());

    test('starts empty', () async {
      expect(await repo.sessions(), isEmpty);
      expect(await repo.session(1), isNull);
      expect(await repo.turns(1), isEmpty);
    });

    test('saves a session with its turns in order', () async {
      final record = sampleSession().copyWith(
        llmModelId: 'm',
        mode: ChatMode.llm,
        topicId: null,
        flagsJson: '{"shown":false}',
      );
      final id = await repo.saveSession(record.copyWith(id: 77), sampleTurns);
      expect(await repo.session(id), record.copyWith(id: id));
      expect(await repo.turns(id), sampleTurns);
    });

    test('lists newest first, up to the limit', () async {
      for (final day in [3, 1, 5, 2, 4]) {
        await repo.saveSession(
          sampleSession(at: DateTime(2026, 12, day), title: 'day $day'),
          const [],
        );
      }
      // Same start time: the one saved later comes first.
      await repo.saveSession(
        sampleSession(at: DateTime(2026, 12, 5), title: 'again'),
        const [],
      );
      expect((await repo.sessions()).map((s) => s.topicTitle), [
        'again',
        'day 5',
        'day 4',
        'day 3',
        'day 2',
        'day 1',
      ]);
      expect((await repo.sessions(limit: 2)).map((s) => s.topicTitle), [
        'again',
        'day 5',
      ]);
    });

    test('the default limit is 50', () async {
      for (var i = 0; i < 52; i++) {
        await repo.saveSession(
          sampleSession(at: DateTime(2026, 1, 1).add(Duration(hours: i))),
          const [],
        );
      }
      expect(await repo.sessions(), hasLength(50));
    });

    test('keeps every persona and UTC times', () async {
      for (final persona in Persona.values) {
        final record = sampleSession(at: DateTime.utc(2026, 12, 1))
            .copyWith(persona: persona);
        final id = await repo.saveSession(record, sampleTurns);
        expect(await repo.session(id), record.copyWith(id: id));
      }
    });

    test('deletes one session and its turns', () async {
      final first = await repo.saveSession(sampleSession(), sampleTurns);
      final second = await repo.saveSession(sampleSession(), sampleTurns);
      await repo.deleteSession(first);
      expect(await repo.session(first), isNull);
      expect(await repo.turns(first), isEmpty);
      expect(await repo.turns(second), sampleTurns);
      await repo.deleteSession(999);
      expect(await repo.sessions(), hasLength(1));
    });

    test('deletes everything', () async {
      final id = await repo.saveSession(sampleSession(), sampleTurns);
      await repo.deleteAll();
      expect(await repo.sessions(), isEmpty);
      expect(await repo.turns(id), isEmpty);
    });

    test('ticks after every write', () async {
      var ticks = 0;
      final sub = repo.changes.listen((_) => ticks++);
      addTearDown(sub.cancel);
      final id = await repo.saveSession(sampleSession(), sampleTurns);
      await repo.deleteSession(id);
      await repo.deleteSession(id); // nothing to delete: no tick
      await repo.deleteAll();
      await pumpEventQueue();
      expect(ticks, 3);
    });
  });
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  _runContract('InMemoryChatRepository', InMemoryChatRepository.new);
  _runContract('DriftChatRepository', DriftChatRepository.inMemory);

  test('deleting a session row cascades to its turns', () async {
    final repo = DriftChatRepository.inMemory();
    addTearDown(repo.close);
    final id = await repo.saveSession(sampleSession(), sampleTurns);
    await repo.database.customStatement(
      'DELETE FROM chat_sessions WHERE id = $id',
    );
    final left = await repo.database.select(repo.database.chatTurns).get();
    expect(left, isEmpty);
  });
}
