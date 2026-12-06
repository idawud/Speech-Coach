/// Keeps a conversation from running on for ever (a phone left listening, answers
/// that are never recognised and so never counted). Counts only time spent
/// conversing, not time paused. Pure Dart.
library;

/// What the guard says.
enum LongSessionLevel {
  /// Carry on.
  ok,

  /// Offer to wrap up.
  suggestWrapUp,

  /// Finish after the answer being given.
  mustFinish,
}

/// Active time of one conversation.
class LongSessionGuard {
  /// Creates the guard.
  LongSessionGuard({
    this.suggestAfter = const Duration(minutes: 15),
    this.finishAfter = const Duration(minutes: 30),
  });

  /// Active time after which wrapping up is offered.
  final Duration suggestAfter;

  /// Active time after which the conversation ends at the next question.
  final Duration finishAfter;

  Duration _before = Duration.zero;
  DateTime? _since;

  /// Starts (or restarts after a pause) counting at [now].
  void run(DateTime now) => _since ??= now;

  /// Stops counting at [now].
  void pause(DateTime now) {
    final since = _since;
    if (since == null) return;
    _before += now.difference(since);
    _since = null;
  }

  /// Time spent conversing up to [now].
  Duration active(DateTime now) {
    final since = _since;
    return since == null ? _before : _before + now.difference(since);
  }

  /// Where the conversation stands at [now].
  LongSessionLevel level(DateTime now) {
    final time = active(now);
    if (time >= finishAfter) return LongSessionLevel.mustFinish;
    if (time >= suggestAfter) return LongSessionLevel.suggestWrapUp;
    return LongSessionLevel.ok;
  }
}
