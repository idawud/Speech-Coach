import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';
import 'package:speech_coach/engine/chat/fakes/fake_conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/answer_comment.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/ui/chat/session/model_users.dart';
import 'package:speech_coach/ui/chat/summary/answer_comment_runner.dart';

const _turns = [
  ChatTurn(role: ChatRole.partner, text: 'Why?'),
  ChatTurn(role: ChatRole.user, text: 'Because it is cheaper.'),
];

/// A fake whose load can be slow or fail, and that counts unloads.
class _Model extends FakeConversationModel {
  Duration loadTime = Duration.zero;
  bool failLoad = false;
  int loads = 0;

  @override
  Future<void> load() async {
    loads++;
    await Future<void>.delayed(loadTime);
    if (failLoad) throw const ChatModelException('no memory');
    await super.load();
  }
}

void _test(String name, void Function(FakeAsync async) body) =>
    test(name, () => fakeAsync(body));

AnswerCommentRunner _runner(_Model model) =>
    AnswerCommentRunner(model: model, topicTitle: 'Cloud costs', turns: _turns);

void _flush(FakeAsync async, [Duration time = Duration.zero]) => async
  ..elapse(time)
  ..flushMicrotasks();

void main() {
  _test('declining lets go of the model and unloads it, once', (async) {
    final model = _Model();
    final runner = _runner(model);
    expect(runner.phase, AnswerCommentPhase.idle);
    runner.decline();
    _flush(async);
    expect(runner.phase, AnswerCommentPhase.none);
    expect(model.unloads, 1);
    expect(model.loads, 0);
    runner
      ..decline()
      ..start();
    runner.dispose();
    _flush(async);
    expect(model.unloads, 1);
    expect(model.loads, 0);
  });

  _test('declining leaves a model another user holds loaded', (async) {
    final model = _Model();
    holdModel(model);
    _runner(model).decline();
    _flush(async);
    expect(model.unloads, 0);
    expect(releaseModel(model), isTrue);
  });

  _test('disposed before it starts, the model is unloaded', (async) {
    final model = _Model();
    _runner(model).dispose();
    _flush(async);
    expect(model.unloads, 1);
  });

  _test('stopped before it starts, it never loads or shows anything', (async) {
    final model = _Model();
    final runner = _runner(model);
    var calls = 0;
    runner.addListener(() => calls++);
    runner.cancel();
    runner.start();
    _flush(async);
    expect(runner.phase, AnswerCommentPhase.none);
    expect(model.loads, 0);
    expect(model.commented, isEmpty);
    expect(model.unloads, 1);
    expect(calls, lessThanOrEqualTo(1));
  });

  _test('writes the comment, then unloads the model it loaded', (async) {
    final model = _Model();
    final runner = _runner(model)..start();
    expect(runner.phase, AnswerCommentPhase.working);
    _flush(async);
    expect(runner.phase, AnswerCommentPhase.ready);
    expect(runner.points, hasLength(2));
    expect(model.commented.single, _turns);
    expect(model.loads, 1);
    expect(model.unloads, 1);
    expect(model.loaded, isFalse);
  });

  _test('does not unload while a conversation still holds the model', (async) {
    final model = _Model();
    holdModel(model);
    final runner = _runner(model)..start();
    _flush(async);
    expect(runner.phase, AnswerCommentPhase.ready);
    expect(model.unloads, 0);
    expect(releaseModel(model), isTrue);
  });

  _test('a model that is already loaded is reused', (async) {
    final model = _Model();
    model.load();
    _flush(async);
    final runner = _runner(model)..start();
    _flush(async);
    expect(runner.phase, AnswerCommentPhase.ready);
    expect(model.loads, 2);
  });

  _test('gives up quietly after the budget, loading included', (async) {
    final model = _Model()..commentDelay = const Duration(seconds: 60);
    final runner = _runner(model)..start();
    _flush(async, const Duration(seconds: 19));
    expect(runner.phase, AnswerCommentPhase.working);
    _flush(async, const Duration(seconds: 2));
    expect(runner.phase, AnswerCommentPhase.none);
    expect(model.commentsCancelled, 1);
    expect(model.unloads, 1);
    expect(async.pendingTimers, isEmpty);

    // A load that eats the budget.
    final slow = _Model()..loadTime = const Duration(seconds: 30);
    final second = _runner(slow)..start();
    _flush(async, const Duration(seconds: 21));
    expect(second.phase, AnswerCommentPhase.none);
    expect(slow.commented, isEmpty);
    expect(slow.unloads, 1);
  });

  _test('skip stops it at once and shows nothing', (async) {
    final model = _Model()..commentDelay = const Duration(seconds: 10);
    final runner = _runner(model)..start();
    _flush(async, const Duration(seconds: 1));
    runner.skip();
    expect(runner.phase, AnswerCommentPhase.none);
    _flush(async);
    expect(model.commentsCancelled, 1);
    expect(model.unloads, 1);
    expect(async.pendingTimers, isEmpty);
  });

  _test('cancel while loading unloads and never asks for a comment', (async) {
    final model = _Model()..loadTime = const Duration(seconds: 5);
    final runner = _runner(model)..start();
    _flush(async, const Duration(seconds: 1));
    runner.cancel();
    _flush(async);
    expect(model.commented, isEmpty);
    expect(model.unloads, 1);
  });

  _test('a model that fails to load, or writes nothing, shows nothing', (
    async,
  ) {
    final bad = _Model()..failLoad = true;
    final one = _runner(bad)..start();
    _flush(async);
    expect(one.phase, AnswerCommentPhase.none);
    expect(bad.unloads, 1);

    final empty = _Model()..comment = null;
    final two = _runner(empty)..start();
    _flush(async);
    expect(two.phase, AnswerCommentPhase.none);
  });

  _test('a model that cannot comment shows nothing and lets go', (async) {
    final model = ScriptedConversationModel(const ['A?']);
    final runner = AnswerCommentRunner(
      model: model,
      topicTitle: 't',
      turns: _turns,
    )..start();
    _flush(async);
    expect(runner.phase, AnswerCommentPhase.none);
    expect(releaseModel(model), isTrue);
  });

  _test('disposed before it starts, it gives the hold back', (async) {
    final model = _Model();
    _runner(model).dispose();
    holdModel(model);
    expect(releaseModel(model), isTrue);
    expect(model.loads, 0);
  });

  _test('starts once and tells its listeners', (async) {
    final model = _Model();
    final runner = _runner(model);
    var calls = 0;
    runner.addListener(() => calls++);
    runner
      ..start()
      ..start();
    _flush(async);
    expect(model.commented, hasLength(1));
    expect(calls, 2);
    runner.dispose();
  });

  test('the label and the budget are the plan\'s', () {
    expect(answerCommentLabel, 'AI opinion, may be wrong');
    expect(answerCommentBudget, const Duration(seconds: 20));
    expect(answerCommentPoints, 2);
  });
}
