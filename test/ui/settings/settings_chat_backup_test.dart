// Export and import of Chat conversations through Settings.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/data/chat/chat_backup.dart';
import 'package:speech_coach/data/chat/chat_providers.dart';
import 'package:speech_coach/data/chat/chat_repository.dart';
import 'package:speech_coach/ui/chat/session/session_registry.dart';
import 'package:speech_coach/ui/settings/settings_screen.dart';

import '../../data/chat/chat_samples.dart';
import '../progress/u4_harness.dart';

class _FailingImport extends FakeProgressRepository {
  _FailingImport() : super(clock: testClock);

  @override
  Future<void> importJson(String json) => Future.error(Exception('disk'));
}

void main() {
  late InMemoryChatRepository chat;
  late MemoryBackupFiles files;
  late FakeProgressRepository progress;
  var stopped = 0;

  setUp(() {
    chat = InMemoryChatRepository();
    files = MemoryBackupFiles();
    progress = FakeProgressRepository(clock: testClock);
    stopped = 0;
  });

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      testApp(
        const SettingsScreen(),
        overrides: [
          ...overridesFor(repo: progress, files: files),
          chatRepositoryProvider.overrideWithValue(chat),
        ],
      ),
    );
    await tester.pumpAndSettle();
    ProviderScope.containerOf(tester.element(find.byType(SettingsScreen)))
        .read(chatSessionRegistryProvider)
        .register(() async => stopped++);
  }

  Future<void> import(WidgetTester tester) async {
    await tester.tap(find.text('Import progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose file'));
    await tester.pumpAndSettle();
  }

  Future<String> fileWithChat(List<String> titles) async {
    final other = InMemoryChatRepository();
    for (final (i, t) in titles.indexed) {
      await other.saveSession(
        sampleSession(at: DateTime.utc(2026, 12, 1 + i), title: t),
        sampleTurns,
      );
    }
    return ChatBackup.addTo(await FakeProgressRepository().exportJson(), other);
  }

  testWidgets('export carries conversations as text only', (tester) async {
    await tester.runAsync(
      () => chat.saveSession(sampleSession(title: 'Mine'), sampleTurns),
    );
    await pump(tester);
    await tester.tap(find.text('Export progress'));
    await tester.pumpAndSettle();
    final text = files.saved.values.single;
    final section = (jsonDecode(text) as Map)['chat'] as Map;
    final sessions = section['sessions'] as List<dynamic>;
    expect((sessions.single as Map<String, dynamic>)['topicTitle'], 'Mine');
    expect(text.toLowerCase(), isNot(contains('audio')));
  });

  testWidgets('import replaces conversations when the file has them', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await chat.saveSession(sampleSession(title: 'Old'), sampleTurns);
      files.toPick = await fileWithChat(['A', 'B']);
    });
    await pump(tester);
    await import(tester);
    final titles = await tester.runAsync(
      () async => [for (final s in await chat.sessions()) s.topicTitle],
    );
    expect(titles, ['B', 'A']);
    expect(find.text('Progress imported.'), findsOneWidget);
  });

  testWidgets('an old file leaves conversations alone', (tester) async {
    await tester.runAsync(() async {
      await chat.saveSession(sampleSession(title: 'Keep'), sampleTurns);
      files.toPick = await FakeProgressRepository().exportJson();
    });
    await pump(tester);
    await import(tester);
    final count = await tester.runAsync(
      () async => (await chat.sessions()).length,
    );
    expect(count, 1);
  });

  testWidgets('a bad chat section changes nothing', (tester) async {
    await tester.runAsync(() async {
      await chat.saveSession(sampleSession(title: 'Keep'), sampleTurns);
      final base = jsonDecode(
        await FakeProgressRepository().exportJson(),
      ) as Map<String, dynamic>;
      base['chat'] = {'version': 1, 'sessions': 'nope'};
      files.toPick = jsonEncode(base);
    });
    await progress.saveProfile(const UserProfile(level: 3));
    await pump(tester);
    await import(tester);
    expect(find.textContaining("isn't a progress backup"), findsOneWidget);
    final titles = await tester.runAsync(
      () async => [for (final s in await chat.sessions()) s.topicTitle],
    );
    expect(titles, ['Keep']);
    expect((await progress.profile()).level, 3);
  });

  testWidgets('a failing progress import puts conversations back', (
    tester,
  ) async {
    progress = _FailingImport();
    await tester.runAsync(() async {
      await chat.saveSession(sampleSession(title: 'Keep'), sampleTurns);
      files.toPick = await fileWithChat(['New']);
    });
    await pump(tester);
    await import(tester);
    expect(find.textContaining("couldn't be imported"), findsOneWidget);
    final titles = await tester.runAsync(
      () async => [for (final s in await chat.sessions()) s.topicTitle],
    );
    expect(titles, ['Keep']);
    expect(await tester.runAsync(() => chat.turns(1)), sampleTurns);
  });

  testWidgets(
    'a newer schema with a good chat section stops and changes nothing',
    (tester) async {
      await tester.runAsync(() async {
        await chat.saveSession(sampleSession(title: 'Keep'), sampleTurns);
        final base =
            jsonDecode(await fileWithChat(['New'])) as Map<String, dynamic>;
        base['schemaVersion'] = 99;
        files.toPick = jsonEncode(base);
      });
      await pump(tester);
      await import(tester);
      expect(find.textContaining("isn't a progress backup"), findsOneWidget);
      expect(stopped, 0);
      final titles = await tester.runAsync(
        () async => [for (final s in await chat.sessions()) s.topicTitle],
      );
      expect(titles, ['Keep']);
    },
  );

  testWidgets('a good import stops an open conversation', (tester) async {
    await tester.runAsync(() async {
      files.toPick = await fileWithChat(['A']);
    });
    await pump(tester);
    await import(tester);
    expect(stopped, 1);
  });

  testWidgets('the confirmation says conversations are replaced', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Import progress'));
    await tester.pumpAndSettle();
    expect(find.textContaining('saved conversations'), findsOneWidget);
    expect(find.textContaining('stops a conversation'), findsOneWidget);
  });
}
