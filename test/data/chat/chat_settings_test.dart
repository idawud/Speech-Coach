import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/providers.dart';
import 'package:speech_coach/data/chat/chat_providers.dart';
import 'package:speech_coach/data/chat/chat_repository.dart';
import 'package:speech_coach/data/chat/chat_settings.dart';
import 'package:speech_coach/data/chat/drift_chat_repository.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';

import 'chat_samples.dart';

void main() {
  test('defaults are 3 s, 5 questions, board member, notes on', () async {
    final settings = await ChatSettingsRepository(InMemoryCoachStore()).load();
    expect(settings, ChatSettings.defaults);
    expect(settings.toJson(), {
      'autoFinishMs': 3000,
      'questions': 5,
      'persona': 'boardMember',
      'fluencyNotes': true,
    });
  });

  test('saved settings survive a new repository on the same file', () async {
    final dir = await Directory.systemTemp.createTemp('chat_store');
    addTearDown(() => dir.delete(recursive: true));
    ChatSettingsRepository repository() => ChatSettingsRepository(
      JsonFileCoachStore(
        directoryProvider: () async => dir,
        fileName: ChatSettingsRepository.storeFileName,
      ),
    );
    const settings = ChatSettings(
      autoFinishMs: 0,
      questions: 8,
      persona: Persona.curiousColleague,
      fluencyNotes: false,
    );
    await repository().save(settings);
    expect(File('${dir.path}/chat_store.json').existsSync(), isTrue);
    expect(await repository().load(), settings);
    expect((await repository().load()).hashCode, settings.hashCode);
    expect('$settings', contains('curiousColleague'));

    await repository().clear();
    expect(await repository().load(), ChatSettings.defaults);
  });

  test('missing and unknown values take their default', () {
    expect(ChatSettings.fromJson(const {}), ChatSettings.defaults);
    expect(
      ChatSettings.fromJson(const {
        'autoFinishMs': 1234,
        'questions': 7,
        'persona': 'pirate',
        'fluencyNotes': 'yes',
      }),
      ChatSettings.defaults,
    );
    for (final ms in autoFinishChoices) {
      expect(ChatSettings.fromJson({'autoFinishMs': ms}).autoFinishMs, ms);
    }
  });

  test('copyWith replaces only what is given', () {
    const base = ChatSettings.defaults;
    expect(base.copyWith(), base);
    expect(base.copyWith(questions: 3).questions, 3);
    expect(base.copyWith(autoFinishMs: 2000).autoFinishMs, 2000);
    expect(
      base.copyWith(persona: Persona.hiringManager).persona,
      Persona.hiringManager,
    );
    expect(base.copyWith(fluencyNotes: false).fluencyNotes, isFalse);
  });

  group('providers', () {
    test('use in-memory stores with fakes', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(chatRepositoryProvider),
        isA<InMemoryChatRepository>(),
      );
      expect(container.read(chatStoreProvider), isA<InMemoryCoachStore>());
      expect(
        await container.read(chatSettingsProvider.future),
        ChatSettings.defaults,
      );
    });

    test('use files without fakes, opening nothing yet', () {
      debugUseFakesOverride = false;
      addTearDown(() => debugUseFakesOverride = true);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(chatRepositoryProvider),
        isA<DriftChatRepository>(),
      );
      final store = container.read(chatStoreProvider) as JsonFileCoachStore;
      expect(store.fileName, 'chat_store.json');
    });

    test('history refreshes after a write', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final sub = container.listen(chatHistoryProvider, (_, _) {});
      addTearDown(sub.close);
      expect(await container.read(chatHistoryProvider.future), isEmpty);
      await container
          .read(chatRepositoryProvider)
          .saveSession(sampleSession(), sampleTurns);
      await pumpEventQueue();
      expect(await container.read(chatHistoryProvider.future), hasLength(1));
    });
  });
}
