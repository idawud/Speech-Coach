// The partner's reply is spoken sentence by sentence while it is still being
// written: every phase and race, on a fake clock.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llama_conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/ui/chat/session/chat_session_controller.dart';

import '../../../engine/chat/llm/manual_llm_engine.dart';
import 'session_fakes.dart';

const _prepared = ['Opener?', 'Prepared two?', 'Prepared three?'];

/// A partner whose reply the test writes by hand.
class _HandPartner implements ConversationModel {
  final replies = <StreamController<String>>[];
  var cancelled = 0;
  var unloads = 0;
  var asked = 0;

  StreamController<String> get current => replies.last;

  @override
  String get id => 'hand';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> load() async {}

  @override
  Stream<String> reply(ConversationContext ctx) {
    asked++;
    late final StreamController<String> controller;
    // Only a reply that was still being written counts as cancelled.
    controller = StreamController<String>(
      onCancel: () {
        if (!controller.isClosed) cancelled++;
      },
    );
    replies.add(controller);
    // The opener is the topic's own.
    if (ctx.history.isEmpty) {
      scheduleMicrotask(() {
        controller.add('Opener?');
        controller.close();
      });
    }
    return controller.stream;
  }

  @override
  Future<void> unload() async => unloads++;

  @override
  Future<void> dispose() async {}
}

class _Rig {
  _Rig(this.async, {ConversationModel? partner}) {
    this.partner = partner ?? hand;
    final guided = ScriptedConversationModel(_prepared);
    final clock = async.getClock(DateTime(2026, 12, 6, 9));
    if (partner case final AcceptsGuidedFallback aware) {
      aware.attachGuided(guided);
    }
    controller = ChatSessionController(
      recorder: live,
      voice: voice,
      transcriber: transcriber,
      partner: this.partner,
      guided: guided,
      mode: ChatMode.llm,
      topicTitle: 'Release plans',
      persona: Persona.boardMember,
      questions: 3,
      autoFinishMs: 3000,
      clock: clock.now,
    );
  }

  final FakeAsync async;
  final hand = _HandPartner();
  late final ConversationModel partner;
  final live = LiveRecorder();
  final voice = GatedVoice();
  final transcriber = ListTranscriber();
  late final ChatSessionController controller;

  ChatPhase get phase => controller.state.phase;

  void run([Duration time = Duration.zero]) {
    async
      ..elapse(time)
      ..flushMicrotasks();
  }

  /// Opener spoken and answered, so the next question comes from the partner.
  void toSecondQuestion() {
    controller.start();
    run(micGuard);
    expect(phase, ChatPhase.listening);
    live.hear(1000);
    controller.finishAnswer();
    run();
  }
}

void _test(String name, void Function(FakeAsync async) body) =>
    test(name, () => fakeAsync(body));

void main() {
  _test('each sentence is spoken as it arrives, the turn is added at the end', (
    async,
  ) {
    final rig = _Rig(async)..toSecondQuestion();
    expect(rig.phase, ChatPhase.thinking);
    final reply = rig.hand.current;

    reply.add('Thanks, that is clear. ');
    rig.run();
    // Spoken while the reply is still being written.
    expect(rig.voice.said.last, 'Thanks, that is clear.');
    expect(rig.phase, ChatPhase.partnerSpeaking);
    expect(rig.controller.state.caption, 'Thanks, that is clear.');
    expect(rig.controller.state.question, 2);
    expect(rig.controller.turns.last.role, ChatRole.user);
    expect(rig.live.startCount, 1);

    reply.add('What is the ');
    rig.run();
    expect(rig.voice.said.last, 'Thanks, that is clear.');
    reply.add('main risk?');
    rig.run();
    expect(rig.voice.said.last, 'What is the main risk?');
    expect(
      rig.controller.state.caption,
      'Thanks, that is clear. What is the main risk?',
    );
    reply.close();
    rig.run(micGuard);
    expect(rig.controller.turns.last.role, ChatRole.partner);
    expect(
      rig.controller.turns.last.text,
      'Thanks, that is clear. What is the main risk?',
    );
    expect(rig.phase, ChatPhase.listening);
    expect(rig.live.startCount, 2);
  });

  _test('the microphone waits for the last sentence and the guard', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.voice.hold = true;
    final reply = rig.hand.current;
    reply
      ..add('First sentence. ')
      ..add('Second sentence? ');
    rig.run(const Duration(seconds: 10));
    expect(rig.voice.said.last, 'First sentence.');
    reply.close();
    rig.run(const Duration(seconds: 10));
    // The first is still being said.
    expect(rig.live.startCount, 1);
    rig.voice.finish();
    rig.run(const Duration(seconds: 10));
    expect(rig.voice.said.last, 'Second sentence?');
    expect(rig.live.startCount, 1);
    rig.voice.finish();
    rig.run(micGuard - const Duration(milliseconds: 1));
    expect(rig.live.startCount, 1);
    rig.run(const Duration(milliseconds: 1));
    expect(rig.live.startCount, 2);
  });

  _test(
    'a stream that fails after a sentence ends with the prepared question',
    (async) {
      final rig = _Rig(async)..toSecondQuestion();
      rig.hand.current
        ..add('That makes sense. ')
        ..addError(const ChatModelException('stopped'));
      rig.run(micGuard);
      expect(rig.voice.said.skip(rig.voice.said.length - 2), [
        'That makes sense.',
        'Prepared two?',
      ]);
      expect(rig.controller.turns.last.text, 'That makes sense. Prepared two?');
      expect(rig.phase, ChatPhase.listening);
    },
  );

  _test('a failure after the question keeps what was said', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.hand.current
      ..add('Why do you say so? ')
      ..addError(const ChatModelException('stopped'));
    rig.run(micGuard);
    expect(rig.controller.turns.last.text, 'Why do you say so?');
    expect(rig.phase, ChatPhase.listening);
  });

  _test('a failure before anything is said stops the conversation', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.hand.current.addError(const ChatModelException('stopped'));
    rig.run();
    expect(rig.phase, ChatPhase.error);
    expect(rig.controller.state.error, ChatSessionError.partner);
    expect(rig.controller.state.canUseGuided, isTrue);
    expect(rig.live.startCount, 1);
  });

  _test('an empty reply stops the conversation', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.hand.current.close();
    rig.run();
    expect(rig.phase, ChatPhase.error);
  });

  _test('pausing mid-reply stops the voice and the generation', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.voice.hold = true;
    rig.hand.current.add('A long first sentence here. ');
    rig.run();
    expect(rig.phase, ChatPhase.partnerSpeaking);
    final stops = rig.voice.stopCount;
    rig.controller.pause();
    rig.run(const Duration(seconds: 5));
    expect(rig.phase, ChatPhase.paused);
    expect(rig.voice.stopCount, greaterThan(stops));
    expect(rig.hand.cancelled, 1);
    // The half-spoken question is not in the transcript, and nothing records.
    expect(rig.controller.turns.last.role, ChatRole.user);
    expect(rig.live.startCount, 1);

    // Resume asks again, with a new reply.
    rig.voice.hold = false;
    rig.controller.resume();
    rig.run();
    expect(rig.hand.asked, 3);
    rig.hand.current
      ..add('A fresh question? ')
      ..close();
    rig.run(micGuard);
    expect(rig.controller.turns.last.text, 'A fresh question?');
    expect(rig.live.startCount, 2);
  });

  _test('abandon, dispose and end stop speech and generation at once', (async) {
    for (final stop in <void Function(ChatSessionController)>[
      (c) => c.abandon(),
      (c) => c.dispose(),
      (c) => c.end(),
    ]) {
      final rig = _Rig(async)..toSecondQuestion();
      rig.voice.hold = true;
      rig.hand.current.add('A long first sentence here. ');
      rig.run();
      final stops = rig.voice.stopCount;
      stop(rig.controller);
      rig.run(const Duration(seconds: 5));
      expect(rig.voice.stopCount, greaterThan(stops));
      expect(rig.hand.cancelled, 1);
      expect(rig.live.isRecording, isFalse);
      expect(rig.live.startCount, 1);
      expect(rig.controller.turns.last.role, ChatRole.user);
      expect(rig.live.discarded, hasLength(1));
      rig.hand.current.add('Late words? ');
      rig.run(const Duration(seconds: 5));
      expect(rig.voice.said, isNot(contains('Late words?')));
    }
  });

  _test('dispose while waiting for the first sentence cancels it', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    expect(rig.phase, ChatPhase.thinking);
    rig.controller.dispose();
    rig.run();
    expect(rig.hand.cancelled, 1);
    expect(rig.hand.unloads, 1);
  });

  _test('skip stops the voice, shows the whole reply, then waits for its end', (
    async,
  ) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.voice.hold = true;
    final reply = rig.hand.current;
    reply.add('First sentence here. ');
    rig.run();
    rig.controller.skip();
    rig.run();
    reply.add('Second sentence here? ');
    rig.run(const Duration(seconds: 5));
    expect(rig.voice.said.last, 'First sentence here.');
    expect(
      rig.controller.state.caption,
      'First sentence here. Second sentence here?',
    );
    // The reply is whole only when the model says so.
    expect(rig.live.startCount, 1);
    reply.close();
    rig.run(micGuard);
    expect(rig.live.startCount, 2);
    expect(
      rig.controller.turns.last.text,
      'First sentence here. Second sentence here?',
    );
  });

  _test('a reply made of one sentence works', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.hand.current
      ..add('Why?')
      ..close();
    rig.run(micGuard);
    expect(rig.controller.turns.last.text, 'Why?');
    expect(rig.live.startCount, 2);
  });

  _test('a reply without a question gets the prepared one', (async) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.hand.current
      ..add('Noted. ')
      ..close();
    rig.run(micGuard);
    expect(rig.controller.turns.last.text, 'Noted. Prepared two?');
  });

  _test('chunks that break an abbreviation across a line do not crash', (
    async,
  ) {
    final rig = _Rig(async)..toSecondQuestion();
    rig.hand.current
      ..add('I met Dr.\nSmith yesterday and ')
      ..add('what is next?')
      ..close();
    rig.run(micGuard);
    expect(rig.phase, ChatPhase.listening);
    expect(
      rig.controller.turns.last.text,
      'I met Dr. Smith yesterday and what is next?',
    );
  });

  _test('a chunk ending in Dr. or a number is not spoken as a sentence', (
    async,
  ) {
    final rig = _Rig(async)..toSecondQuestion();
    final reply = rig.hand.current..add('Dr.');
    rig.run();
    expect(rig.voice.said.where((s) => s == 'Dr.'), isEmpty);
    reply.add(' Smith asked about version 3.');
    rig.run();
    expect(rig.voice.said.where((s) => s.endsWith('Dr.')), isEmpty);
    expect(rig.voice.said.where((s) => s.endsWith('3.')), isEmpty);
    reply
      ..add('5 and the cost. Why?')
      ..close();
    rig.run(micGuard);
    expect(rig.voice.said.skip(rig.voice.said.length - 2), [
      'Dr. Smith asked about version 3.5 and the cost.',
      'Why?',
    ]);
  });

  _test('any chunking gives the same sentences', (async) {
    const text = 'Thanks, that is clear. Dr. Lee asked about v3. What is next?';
    for (final size in [1, 3, 7, text.length]) {
      final rig = _Rig(async)..toSecondQuestion();
      final reply = rig.hand.current;
      for (var i = 0; i < text.length; i += size) {
        reply.add(
          text.substring(i, i + size > text.length ? text.length : i + size),
        );
      }
      reply.close();
      rig.run(micGuard);
      expect(rig.controller.turns.last.text, text, reason: 'size $size');
    }
  });

  group('with the real model', () {
    late ManualLlmEngine engine;
    late LlamaConversationModel model;

    _Rig make(
      FakeAsync async, {
      Duration timeout = const Duration(seconds: 20),
    }) {
      engine = ManualLlmEngine();
      model = LlamaConversationModel(
        modelId: 'm',
        locate: () async => '/m.gguf',
        createEngine: () => engine,
        replyTimeout: timeout,
      );
      return _Rig(async, partner: model);
    }

    const slow =
        'Good point on the rollout and the numbers, thanks very much. ';
    const more = 'We should plan it carefully and then watch the first week. ';

    _test('the first sentence is spoken before the model has finished', (
      async,
    ) {
      final rig = make(async)..toSecondQuestion();
      engine.write(slow);
      engine.write(more);
      rig.run();
      expect(rig.voice.said.last, slow.trim());
      expect(rig.controller.turns.last.role, ChatRole.user);
      engine.write('How would you start?');
      rig.run(micGuard);
      expect(rig.controller.turns.last.text, endsWith('How would you start?'));
      expect(rig.live.startCount, 2);
    });

    _test('a remark found later is never spoken', (async) {
      final rig = make(async)..toSecondQuestion();
      engine.write(slow);
      engine.write(more);
      rig.run();
      engine.write('Your accent is lovely. Why?');
      rig.run(micGuard);
      expect(rig.voice.said, isNot(contains(contains('accent'))));
      expect(rig.controller.turns.last.text, endsWith('Prepared two?'));
      expect(rig.controller.turns.last.text, isNot(contains('accent')));
    });

    _test('a timeout mid-reply ends with the prepared question', (async) {
      final rig = make(async, timeout: const Duration(seconds: 3))
        ..toSecondQuestion();
      engine.write(slow);
      engine.write(more);
      rig.run();
      rig.run(const Duration(seconds: 4));
      rig.run(micGuard);
      expect(rig.controller.turns.last.text, endsWith('Prepared two?'));
      expect(rig.live.startCount, 2);
    });

    _test('a timeout before any word falls back to the prepared turn', (async) {
      final rig = make(async, timeout: const Duration(seconds: 3))
        ..toSecondQuestion();
      rig.run(const Duration(seconds: 4));
      rig.run(micGuard);
      expect(rig.controller.turns.last.text, 'Prepared two?');
    });

    _test('pausing mid-sentence stops the engine and is not a failure', (
      async,
    ) {
      final rig = make(async)..toSecondQuestion();
      for (var i = 0; i < 3; i++) {
        rig.voice.hold = true;
        engine.write(slow);
        engine.write(more);
        rig.run();
        rig.controller.pause();
        rig.run();
        expect(engine.cancels, greaterThan(i));
        rig.voice.hold = false;
        rig.controller.resume();
        rig.run();
      }
      // Three cancelled replies in a row: the model is still asked.
      expect(engine.generations, 4);
      engine.write('Right. Why?');
      rig.run(micGuard);
      expect(rig.controller.turns.last.text, 'Right. Why?');
      expect(model.fallbackTurns, 0);
    });
  });
}
