import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../engine/chat/llm/answer_comment.dart';
import '../../../engine/chat/llm/conversation_model.dart';
import '../session/model_users.dart';

/// Where the comment on the answers is.
enum AnswerCommentPhase {
  /// Not started: nothing is shown.
  idle,

  /// Being written; the user may skip it.
  working,

  /// Ready to show.
  ready,

  /// Nothing to show: skipped, failed, too slow or not allowed by the checks.
  none,
}

/// Writes the optional comment on the content of the answers (Phase 6) with the
/// on-device model, after the summary is on screen. Never throws, never logs the
/// text, stores nothing: the comment lives only in this object.
///
/// The model is held (so a conversation closing at the same time does not unload
/// it), loaded if it is not (a loaded one is reused), and unloaded when this was its
/// last user. The whole job, loading included, gets [budget].
class AnswerCommentRunner extends ChangeNotifier {
  /// Creates the runner. [model] must implement [CommentsOnAnswers].
  AnswerCommentRunner({
    required this.model,
    required this.topicTitle,
    required this.turns,
    this.budget = answerCommentBudget,
  }) {
    // At once, so a conversation that is closing leaves the model loaded.
    holdModel(model);
  }

  /// The model.
  final ConversationModel model;

  /// The topic.
  final String topicTitle;

  /// The transcript: all the comment is made from.
  final List<ChatTurn> turns;

  /// Time allowed.
  final Duration budget;

  AnswerCommentPhase _phase = AnswerCommentPhase.idle;
  List<String> _points = const [];
  final _stop = Completer<void>();
  bool _started = false;
  bool _disposed = false;
  Future<void> _closed = Future<void>.value();

  /// Where it is.
  AnswerCommentPhase get phase => _phase;

  /// The two points, when [phase] is [AnswerCommentPhase.ready].
  List<String> get points => _points;

  /// Completes when the model has been let go of (tests).
  Future<void> get closed => _closed;

  /// Starts writing; once.
  void start() {
    if (_started) return;
    _started = true;
    // Stopped before it began (Delete all, leaving): nothing is shown or loaded.
    if (!_stop.isCompleted) {
      _phase = AnswerCommentPhase.working;
      notifyListeners();
    }
    _closed = _run();
  }

  /// Decides not to write a comment (the switch is off, the model is gone): lets go
  /// of the model at once, unloading it if nobody else uses it, and shows nothing.
  void decline() {
    _stopNow();
    if (_started) return;
    _started = true;
    _closed = _letGo();
  }

  bool _letGone = false;

  /// Gives the hold on the model back, once; unloads it when this was the last user.
  Future<void> _letGo() async {
    if (_letGone) return;
    _letGone = true;
    if (!releaseModel(model)) return;
    try {
      await model.unload();
    } on Object catch (e) {
      debugPrint('Chat: unloading the model failed (${e.runtimeType}).');
    }
  }

  /// The user does not want it: stops at once and shows nothing.
  void skip() => _stopNow();

  /// Stops at once and shows nothing, also if the comment is already on screen (the
  /// data it was made from was deleted).
  void cancel() => _stopNow();

  void _stopNow() {
    if (!_stop.isCompleted) _stop.complete();
    // Also takes down a comment already on screen.
    if (_phase != AnswerCommentPhase.none && !_disposed) {
      _phase = AnswerCommentPhase.none;
      _points = const [];
      notifyListeners();
    }
  }

  void _set(AnswerCommentPhase phase, [List<String> points = const []]) {
    if (_disposed || _phase != AnswerCommentPhase.working) return;
    _phase = phase;
    _points = points;
    notifyListeners();
  }

  Future<void> _run() async {
    final timer = Timer(budget, _stopNow);
    AnswerCommentJob? job;
    try {
      final commenter = model;
      if (_stop.isCompleted || commenter is! CommentsOnAnswers) return;
      await Future.any<void>([model.load(), _stop.future]);
      if (_stop.isCompleted) return;
      job = (commenter as CommentsOnAnswers).commentOnAnswers(
        topicTitle: topicTitle,
        turns: turns,
      );
      final points = await Future.any<List<String>?>([
        job.result,
        _stop.future.then((_) => null),
      ]);
      if (_stop.isCompleted || points == null) return;
      _set(AnswerCommentPhase.ready, points);
    } on Object catch (e) {
      // Only the kind: the text holds what the user said.
      debugPrint('Chat: no comment on the answers (${e.runtimeType}).');
    } finally {
      timer.cancel();
      job?.cancel();
      if (!_stop.isCompleted) _stop.complete();
      _set(AnswerCommentPhase.none);
      await _letGo();
    }
  }

  @override
  void dispose() {
    // Never started: the hold is given back, and the model unloaded if it was the
    // last user.
    if (!_started) {
      _started = true;
      _closed = _letGo();
    }
    _disposed = true;
    if (!_stop.isCompleted) _stop.complete();
    super.dispose();
  }
}
