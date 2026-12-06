import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fake_progress_repository.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/data/chat/chat_backup.dart';
import 'package:speech_coach/data/chat/chat_repository.dart';
import 'package:speech_coach/data/chat/drift_chat_repository.dart';
import 'package:speech_coach/data/progress/drift_progress_repository.dart';

import 'chat_samples.dart';

void main() {
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  late DriftChatRepository repo;
  setUp(() => repo = DriftChatRepository.inMemory());
  tearDown(() => repo.close());

  Future<String> exportWithChat(ChatRepository from) async =>
      ChatBackup.addTo(await FakeProgressRepository().exportJson(), from);

  test('conversations round-trip, oldest first, with fresh ids', () async {
    await repo.saveSession(
      sampleSession(at: DateTime.utc(2026, 12, 3), flagsJson: '{"a":1}'),
      sampleTurns,
    );
    await repo.saveSession(
      sampleSession(at: DateTime.utc(2026, 12, 1), title: 'First'),
      const [],
    );
    final json = await exportWithChat(repo);

    final other = DriftChatRepository.inMemory();
    addTearDown(other.close);
    await other.saveSession(sampleSession(title: 'Gone'), sampleTurns);
    final previous = await ChatBackup.apply(ChatBackup.parse(json), other);
    expect(previous!.single.$1.topicTitle, 'Gone');

    final sessions = await other.sessions();
    expect(
      [for (final s in sessions) s.topicTitle],
      ['Rewrite or refactor', 'First'],
    );
    final first = sessions.last;
    expect(
      first.id,
      lessThan(sessions.first.id!),
      reason: 'oldest gets the lower id',
    );
    expect(sessions.first.flagsJson, '{"a":1}');
    expect(await other.turns(sessions.first.id!), sampleTurns);
    expect(await other.turns(first.id!), isEmpty);
  });

  test(
    'the file still parses as a ProgressBackup and keeps the section',
    () async {
      await repo.saveSession(sampleSession(), sampleTurns);
      final json = await exportWithChat(repo);
      final backup = DriftProgressRepository.parseBackup(json);
      expect(backup.chat!['version'], 1);
      expect(ProgressBackup.fromJson(backup.toJson()).chat, backup.chat);
    },
  );

  test('an old file (no chat) leaves conversations alone', () async {
    await repo.saveSession(sampleSession(), sampleTurns);
    final old = await FakeProgressRepository().exportJson();
    expect(ChatBackup.parse(old), isNull);
    expect(await ChatBackup.apply(null, repo), isNull);
    expect(await repo.sessions(), hasLength(1));
  });

  test('a section from a newer app is ignored', () {
    final json = jsonEncode({
      'chat': {'version': 2, 'sessions': 'anything'},
    });
    expect(ChatBackup.parse(json), isNull);
  });

  test('an empty section replaces with nothing', () async {
    await repo.saveSession(sampleSession(), sampleTurns);
    final json = jsonEncode({
      'chat': {'version': 1, 'sessions': <Object>[]},
    });
    await ChatBackup.apply(ChatBackup.parse(json), repo);
    expect(await repo.sessions(), isEmpty);
  });

  group('a bad section is rejected before anything changes', () {
    Map<String, dynamic> good() {
      final s = <String, dynamic>{
        'startedAt': '2026-12-01T09:00:00Z',
        'endedAt': '2026-12-01T09:06:00Z',
        'topicId': null,
        'topicTitle': 't',
        'persona': 'hiringManager',
        'mode': 'llm',
        'llmModelId': null,
        'asrModelId': 'a',
        'metricsJson': '{}',
        'flagsJson': null,
        'analysisVersion': 1,
        'turns': [
          {
            'role': 'user',
            'body': 'hi',
            'offsetMs': 0,
            'durationMs': 5,
            'regionsJson': null,
            'metricsJson': null,
          },
        ],
      };
      return s;
    }

    String doc(Map<String, dynamic> s) => jsonEncode({
      'chat': {
        'version': 1,
        'sessions': [s],
      },
    });

    test(
      'the good one parses',
      () => expect(ChatBackup.parse(doc(good())), hasLength(1)),
    );

    final breakers = <String, void Function(Map<String, dynamic>)>{
      'date': (s) => s['startedAt'] = 'yesterday',
      'persona': (s) => s['persona'] = 'wizard',
      'mode': (s) => s['mode'] = 3,
      'title': (s) => s['topicTitle'] = null,
      'figures': (s) => s['metricsJson'] = '{not json',
      'version': (s) => s['analysisVersion'] = -1,
      'turns': (s) => s['turns'] = 'x',
      'a turn': (s) => s['turns'] = [1],
      'role': (s) => ((s['turns'] as List).first as Map)['role'] = 'robot',
      'turn figures': (s) =>
          ((s['turns'] as List).first as Map)['regionsJson'] = 'oops',
    };
    for (final MapEntry(:key, :value) in breakers.entries) {
      test('bad $key', () async {
        await repo.saveSession(sampleSession(), sampleTurns);
        final s = good();
        value(s);
        expect(() => ChatBackup.parse(doc(s)), throwsFormatException);
        expect(await repo.sessions(), hasLength(1));
      });
    }

    test('wrong shapes', () {
      for (final chat in <Object>[
        'x',
        {'version': 'x', 'sessions': <Object>[]},
        {'version': 0, 'sessions': <Object>[]},
        {'version': 1, 'sessions': 5},
        {
          'version': 1,
          'sessions': [5],
        },
      ]) {
        expect(
          () => ChatBackup.parse(jsonEncode({'chat': chat})),
          throwsFormatException,
          reason: '$chat',
        );
      }
    });
  });

  test('the export holds no audio and no file path', () async {
    await repo.saveSession(sampleSession(), sampleTurns);
    final text = await exportWithChat(repo);
    final chat = (jsonDecode(text) as Map)['chat'] as Map;
    final keys = <String>{};
    void walk(Object? v) {
      if (v is Map) {
        for (final e in v.entries) {
          keys.add(e.key as String);
          walk(e.value);
        }
      } else if (v is List) {
        v.forEach(walk);
      }
    }

    walk(chat);
    expect(
      keys.where(
        (k) => RegExp(
          'audio|path|wav|file|clip',
          caseSensitive: false,
        ).hasMatch(k),
      ),
      isEmpty,
    );
  });

  test('1,000 conversations export and import quickly', () async {
    for (var i = 0; i < 1000; i++) {
      await repo.saveSession(
        sampleSession(at: DateTime.utc(2026, 1, 1).add(Duration(hours: i))),
        sampleTurns,
      );
    }
    final watch = Stopwatch()..start();
    final json = await exportWithChat(repo);
    final parsed = ChatBackup.parse(json)!;
    final other = DriftChatRepository.inMemory();
    addTearDown(other.close);
    await ChatBackup.apply(parsed, other);
    watch.stop();
    expect(await other.sessions(limit: 5000), hasLength(1000));
    expect(watch.elapsedMilliseconds, lessThan(5000));
  });

  test('replaceAll in memory matches', () async {
    final mem = InMemoryChatRepository();
    await mem.saveSession(sampleSession(), sampleTurns);
    await mem.replaceAll([(sampleSession(title: 'n'), sampleTurns)]);
    expect((await mem.sessions()).single.topicTitle, 'n');
    expect((await mem.sessions()).single.id, 1);
  });
}
