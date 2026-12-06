// The model lets a reply out sentence by sentence while the engine is still
// writing it.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llama_conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';

import 'manual_llm_engine.dart';

const _questions = ['Opener?', 'Second one?', 'Third one?'];
const _slow = 'Good point on the rollout and the numbers, thanks very much. ';

ConversationContext _ctx() => const ConversationContext(
  topicTitle: 'Cloud costs',
  persona: Persona.boardMember,
  history: [
    ChatTurn(role: ChatRole.partner, text: 'Opener?'),
    ChatTurn(role: ChatRole.user, text: 'I think so.'),
  ],
);

void _test(String name, void Function(FakeAsync async) body) =>
    test(name, () => fakeAsync(body));

void main() {
  late ManualLlmEngine engine;
  late LlamaConversationModel model;
  late List<String> heard;
  var done = false;
  Object? error;

  void flush(FakeAsync async) => async
    ..flushMicrotasks()
    ..elapse(Duration.zero)
    ..flushMicrotasks();

  /// Loads the model and starts listening to a reply.
  StreamSubscription<String> listen(
    FakeAsync async, {
    Duration timeout = const Duration(seconds: 5),
  }) {
    model = LlamaConversationModel(
      modelId: 'm',
      locate: () async => '/m.gguf',
      createEngine: () => engine,
      scripted: ScriptedConversationModel(_questions),
      replyTimeout: timeout,
    );
    model.load();
    flush(async);
    return model
        .reply(_ctx())
        .listen(
          heard.add,
          onError: (Object e) => error = e,
          onDone: () => done = true,
        );
  }

  setUp(() {
    engine = ManualLlmEngine();
    heard = [];
    done = false;
    error = null;
  });

  _test('the first sentence is out before the engine has finished', (async) {
    listen(async);
    flush(async);
    engine.write(_slow);
    flush(async);
    expect(heard, isEmpty);
    engine.write('It all depends on ');
    flush(async);
    expect(heard, isEmpty);
    engine.write('what we measure in production');
    flush(async);
    expect(heard, [
      'Good point on the rollout and the numbers, thanks very much.',
    ]);
    expect(done, isFalse);
    engine.write(', so how would you do it?');
    flush(async);
    expect(
      heard.last,
      ' It all depends on what we measure in production, so how would you do it?',
    );
    expect(done, isTrue);
    // Stopped at the question.
    expect(engine.cancels, greaterThan(0));
  });

  _test('a remark found later is never spoken; the prepared question ends', (
    async,
  ) {
    listen(async);
    flush(async);
    engine.write(_slow);
    engine.write('We should plan it carefully and then watch the first week. ');
    flush(async);
    expect(heard, hasLength(1));
    engine.write('Your accent was lovely, though. Why?');
    flush(async);
    expect(heard, [
      'Good point on the rollout and the numbers, thanks very much.',
      ' Second one?',
    ]);
    expect(done, isTrue);
    expect(model.fallbackTurns, 1);
  });

  _test('an error mid-stream ends with the prepared question', (async) {
    listen(async);
    flush(async);
    engine.write(_slow);
    engine.write('We should plan it carefully and then watch the first week. ');
    flush(async);
    engine.fail();
    flush(async);
    expect(heard.first, startsWith('Good point'));
    expect(heard.last, ' Second one?');
    expect(done, isTrue);
    expect(error, isNull);
  });

  _test('a timeout mid-stream ends with the prepared question', (async) {
    listen(async, timeout: const Duration(seconds: 3));
    flush(async);
    engine.write(_slow);
    engine.write('We should plan it carefully and then watch the first week. ');
    flush(async);
    async.elapse(const Duration(seconds: 4));
    expect(heard.last, ' Second one?');
    expect(done, isTrue);
    expect(model.fallbackTurns, 1);
  });

  _test('cancelling mid-sentence stops the engine and says nothing more', (
    async,
  ) {
    final sub = listen(async);
    flush(async);
    engine.write(_slow);
    engine.write('We should plan it carefully and then watch the first week. ');
    flush(async);
    final before = heard.length;
    sub.cancel();
    flush(async);
    expect(engine.cancels, greaterThan(0));
    expect(heard, hasLength(before));
    // Not the model's fault: the next reply still goes to the model.
    final second = listen(async);
    flush(async);
    expect(engine.generations, 2);
    second.cancel();
    flush(async);
  });

  _test('cancelling before the engine has said anything counts nothing', (
    async,
  ) {
    for (var i = 0; i < 3; i++) {
      final sub = listen(async);
      flush(async);
      sub.cancel();
      flush(async);
    }
    heard.clear();
    listen(async);
    flush(async);
    // Still asks the engine after three cancelled replies.
    expect(engine.generations, 4);
    engine.write('Ok. Why?');
    flush(async);
    expect(heard, ['Ok.', ' Why?']);
  });

  _test('a hanging engine is cut off when the listener leaves', (async) {
    final sub = listen(async);
    flush(async);
    sub.cancel();
    flush(async);
    expect(engine.cancels, greaterThan(0));
    // No timer is left behind.
    expect(async.pendingTimers, isEmpty);
  });

  _test('a reply cancelled while waiting for an older one never starts', (
    async,
  ) {
    final first = listen(async);
    flush(async);
    // Superseded: the second waits for the first to let go.
    final secondHeard = <String>[];
    final second = model.reply(_ctx()).listen(secondHeard.add);
    flush(async);
    second.cancel();
    first.cancel();
    flush(async);
    expect(secondHeard, isEmpty);
    expect(engine.generations, lessThanOrEqualTo(2));
  });

  _test('the opener and the fallback are spoken without the engine', (async) {
    model = LlamaConversationModel(
      modelId: 'm',
      locate: () async => '/m.gguf',
      createEngine: () => engine,
      scripted: ScriptedConversationModel(const ['One. Two?', 'B?']),
    );
    final lines = <String>[];
    model
        .reply(
          const ConversationContext(
            topicTitle: 't',
            persona: Persona.boardMember,
            history: [],
          ),
        )
        .listen(lines.add);
    flush(async);
    expect(lines, ['One.', ' Two?']);
    expect(engine.generations, 0);
  });

  _test('a cancelled waiter does not let the next generation start early', (
    async,
  ) {
    listen(async);
    flush(async);
    engine.write('Hello there');
    flush(async);
    // The second cancel call is the first reply winding down.
    final gate = engine.cancelGates[2] = Completer<void>();
    final b = model.reply(_ctx()).listen((_) {});
    flush(async);
    b.cancel();
    flush(async);
    final c = model.reply(_ctx()).listen((_) {});
    flush(async);
    expect(engine.generations, 1);
    gate.complete();
    flush(async);
    expect(engine.generations, 2);
    c.cancel();
    flush(async);
  });
}
