import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llama_conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llm_engine.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';

import 'fake_llm_engine.dart';

const _questions = ['Opener?', 'Second one?', 'Third one?', 'Fourth one?'];

ConversationContext _ctx({int answers = 1, String said = 'I think so.'}) =>
    ConversationContext(
      topicTitle: 'Cloud costs',
      persona: Persona.boardMember,
      history: [
        for (var i = 0; i < answers; i++) ...[
          ChatTurn(role: ChatRole.partner, text: _questions[i]),
          ChatTurn(role: ChatRole.user, text: said),
        ],
      ],
    );

void main() {
  late FakeLlmEngine engine;
  late String? path;
  late LlamaConversationModel model;

  LlamaConversationModel make({
    Duration replyTimeout = const Duration(seconds: 5),
    Duration loadTimeout = const Duration(seconds: 5),
  }) => LlamaConversationModel(
    modelId: 'qwen-test',
    locate: () async => path,
    createEngine: () => engine,
    scripted: ScriptedConversationModel(_questions),
    replyTimeout: replyTimeout,
    loadTimeout: loadTimeout,
  );

  Future<String> say(ConversationContext ctx) => model.reply(ctx).join();

  setUp(() {
    engine = FakeLlmEngine();
    path = '/models/qwen.gguf';
    model = make();
  });

  group('availability and loading', () {
    test('is available once the file is on the phone', () async {
      expect(model.id, 'qwen-test');
      expect(await model.isAvailable(), isTrue);
      path = null;
      expect(await model.isAvailable(), isFalse);
    });

    test('loads the file once and unloads', () async {
      await model.load();
      await model.load();
      expect(engine.loadedPaths, ['/models/qwen.gguf']);
      expect(engine.loaded, isTrue);
      await model.unload();
      expect(engine.loaded, isFalse);
      expect(engine.unloads, 1);
      await model.unload();
      expect(engine.unloads, 1);
      await model.load();
      expect(engine.loadedPaths, hasLength(2));
      await model.dispose();
      expect(engine.unloads, 2);
    });

    test('two loads at once make one engine', () async {
      engine.loadDelay = const Duration(milliseconds: 20);
      await Future.wait([model.load(), model.load()]);
      expect(engine.loadCalls, 1);
      expect(engine.loaded, isTrue);
    });

    test('an unload during a load leaves nothing loaded', () async {
      engine.loadDelay = const Duration(milliseconds: 30);
      final loading = model.load();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await model.unload();
      await expectLater(loading, throwsA(isA<ChatModelException>()));
      expect(engine.loaded, isFalse);
      expect(engine.unloads, greaterThan(0));
      // Nothing is held: the next turn is the prepared one.
      expect(await say(_ctx()), 'Second one?');
      expect(engine.prompts, isEmpty);
    });

    test('says so when the file is missing', () async {
      path = null;
      await expectLater(model.load(), throwsA(isA<ChatModelException>()));
    });

    test('says so when the engine cannot load, and cleans up', () async {
      engine.failLoad = true;
      await expectLater(model.load(), throwsA(isA<ChatModelException>()));
      expect(engine.unloads, 1);
    });

    test('gives up on a load that takes too long', () async {
      engine.loadDelay = const Duration(seconds: 1);
      model = make(loadTimeout: const Duration(milliseconds: 20));
      await expectLater(model.load(), throwsA(isA<ChatModelException>()));
    });
  });

  group('replies', () {
    setUp(() async => model.load());

    test('says the cleaned reply, sentence by sentence', () async {
      engine.deltas = ['**Good** ', 'point. ', 'What ', 'is ', 'the ', 'risk?'];
      final parts = await model.reply(_ctx()).toList();
      expect(parts, ['Good point.', ' What is the risk?']);
      expect(model.fallbackTurns, 0);
    });

    test('stops the model at the first question', () async {
      engine.deltas = ['Right. ', 'Why?', ' And', ' also', ' how?'];
      expect(await say(_ctx()), 'Right. Why?');
      expect(engine.delivered, lessThan(5));
      expect(engine.cancels, greaterThan(0));
    });

    test('tells the model the conversation so far', () async {
      await say(_ctx(said: 'We moved to spot instances.'));
      final prompt = engine.prompts.single;
      expect(prompt.first.role, LlmRole.system);
      expect(prompt.first.text, contains('Cloud costs'));
      expect(prompt.map((m) => m.role), [
        LlmRole.system,
        LlmRole.assistant,
        LlmRole.user,
      ]);
      expect(prompt.last.text, 'We moved to spot instances.');
    });

    test('the first line is the topic opener, without the model', () async {
      expect(await say(_ctx(answers: 0)), 'Opener?');
      expect(engine.prompts, isEmpty);
    });

    test('adds the next prepared question when there is none', () async {
      engine.deltas = ['That makes sense.'];
      expect(await say(_ctx()), 'That makes sense. Second one?');
      expect(model.fallbackTurns, 0);
    });

    test('uses the prepared question when the model errors', () async {
      engine.failGenerate = true;
      expect(await say(_ctx()), 'Second one?');
      expect(model.fallbackTurns, 1);
      engine.failGenerate = false;
      engine.deltas = ['Ok. Why?'];
      expect(await say(_ctx(answers: 2)), 'Ok. Why?');
      expect(model.fallbackTurns, 1);
    });

    test('uses the prepared question when nothing usable comes back', () async {
      engine.deltas = ['<think>hmm</think>'];
      expect(await say(_ctx()), 'Second one?');
      engine.deltas = ['You have a stammer, why?'];
      expect(await say(_ctx()), 'Second one?');
      engine.deltas = [];
      expect(await say(_ctx()), 'Second one?');
      expect(model.fallbackTurns, 3);
    });

    test('uses the prepared question when the model takes too long', () async {
      model = make(replyTimeout: const Duration(milliseconds: 30));
      await model.load();
      engine.hang = true;
      expect(await say(_ctx()), 'Second one?');
      expect(model.fallbackTurns, 1);
      expect(engine.cancels, greaterThan(0));
    });

    test(
      'leaves a model that failed twice alone until the next load',
      () async {
        engine.failGenerate = true;
        await say(_ctx());
        await say(_ctx());
        final asked = engine.prompts.length;
        engine.failGenerate = false;
        engine.deltas = ['Ok. Why?'];
        expect(await say(_ctx(answers: 2)), 'Third one?');
        expect(engine.prompts, hasLength(asked));
        expect(model.fallbackTurns, 3);
        await model.unload();
        await model.load();
        expect(model.fallbackTurns, 0);
        expect(await say(_ctx(answers: 2)), 'Ok. Why?');
      },
    );

    test('a good turn clears the count of failures', () async {
      engine.failGenerate = true;
      await say(_ctx());
      engine.failGenerate = false;
      engine.deltas = ['Ok. Why?'];
      await say(_ctx());
      engine.failGenerate = true;
      await say(_ctx());
      engine.failGenerate = false;
      expect(await say(_ctx()), 'Ok. Why?');
    });

    test('every reply ends with a question', () async {
      engine.deltas = ['Good. ', 'Fine. ', 'Right. ', 'What is the risk?'];
      expect(await say(_ctx()), 'Good. Fine. Right. Second one?');
      engine.deltas = ['Interesting. ', '(Is this clear?)'];
      expect(await say(_ctx()), 'Interesting. Second one?');
      engine.deltas = ['Right. ', 'Why do you think so?'];
      expect(await say(_ctx()), 'Right. Why do you think so?');
      expect(model.fallbackTurns, 0);
    });

    test(
      'a reply cut short by an unload is not counted as a failure',
      () async {
        for (var i = 0; i < 3; i++) {
          engine.hang = true;
          final reply = say(_ctx());
          await Future<void>.delayed(const Duration(milliseconds: 5));
          await model.unload();
          expect(await reply, 'Second one?');
          await model.load();
        }
        engine
          ..hang = false
          ..deltas = ['Ok. Why?'];
        expect(await say(_ctx()), 'Ok. Why?');
      },
    );

    test('a reply superseded by a newer one is not counted either', () async {
      for (var i = 0; i < 3; i++) {
        engine.hang = true;
        final first = say(_ctx());
        await Future<void>.delayed(const Duration(milliseconds: 5));
        engine.hang = false;
        engine.deltas = ['Ok. Why?'];
        final second = await say(_ctx());
        expect(second, 'Ok. Why?');
        expect(await first, 'Second one?');
      }
      expect(await say(_ctx()), 'Ok. Why?');
    });

    test('falls back before the model is loaded', () async {
      await model.unload();
      expect(await say(_ctx()), 'Second one?');
      expect(engine.prompts, isEmpty);
    });

    test('fallback follows the guided partner it is given', () async {
      model.attachGuided(ScriptedConversationModel(const ['A?', 'B?', 'C?']));
      engine.failGenerate = true;
      expect(await say(_ctx()), 'B?');
    });

    test('two replies never run at the same time', () async {
      engine.deltas = ['One. ', 'Why?'];
      final both = await Future.wait([say(_ctx()), say(_ctx())]);
      expect(both, ['One. Why?', 'One. Why?']);
      expect(engine.prompts, hasLength(2));
    });
  });

  test('without a guided partner the closing line is the fallback', () async {
    model = LlamaConversationModel(
      modelId: 'm',
      locate: () async => path,
      createEngine: () => engine,
    );
    await model.load();
    engine.failGenerate = true;
    expect(await say(_ctx()), scriptedClosingLine);
  });

  test('a generation that never ends is cut off on unload', () async {
    await model.load();
    engine.hang = true;
    final reply = say(_ctx());
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await model.unload();
    expect(engine.unloads, 1);
    unawaited(
      reply.timeout(const Duration(milliseconds: 1), onTimeout: () => ''),
    );
  });
}
