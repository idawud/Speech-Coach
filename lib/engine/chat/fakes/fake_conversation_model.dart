import 'dart:async';

import '../chat_errors.dart';
import '../llm/answer_comment.dart';
import '../llm/conversation_model.dart';

/// [ConversationModel] that says its [replies] in order, then starts again.
class FakeConversationModel implements ConversationModel, CommentsOnAnswers {
  /// Creates the fake.
  FakeConversationModel({
    this.available = true,
    this.comment = const [
      'You gave a clear first step.',
      'The cost trade-off could use a number.',
    ],
    this.commentDelay = Duration.zero,
    this.replies = const [
      'I see. What would you recommend, and why?',
      "Understood. What's the biggest risk?",
    ],
  });

  /// Returned by [isAvailable]; [load] throws when false.
  bool available;

  /// What it says.
  final List<String> replies;

  /// The two points of its comment; null gives no comment.
  List<String>? comment;

  /// How long writing a comment takes (a hang when very long).
  Duration commentDelay;

  /// Transcripts it was asked to comment on.
  final List<List<ChatTurn>> commented = [];

  /// Comment jobs cancelled before they finished.
  int commentsCancelled = 0;

  @override
  AnswerCommentJob commentOnAnswers({
    required String topicTitle,
    required List<ChatTurn> turns,
  }) {
    commented.add(turns);
    final done = Completer<List<String>?>();
    final timer = Timer(commentDelay, () {
      if (!done.isCompleted) done.complete(comment);
    });
    return _FakeJob(done, () {
      timer.cancel();
      if (!done.isCompleted) {
        commentsCancelled++;
        done.complete(null);
      }
    });
  }

  /// Every context [reply] was asked about.
  final List<ConversationContext> asked = [];

  /// Whether [load] has succeeded since the last [unload].
  bool loaded = false;

  /// How often [unload] was called.
  int unloads = 0;

  @override
  String get id => 'fake-llm';

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> load() async {
    if (!available) throw const ChatModelException('Not available');
    loaded = true;
  }

  @override
  Stream<String> reply(ConversationContext ctx) async* {
    asked.add(ctx);
    final words = replies[(asked.length - 1) % replies.length].split(' ');
    for (final (i, word) in words.indexed) {
      yield i == 0 ? word : ' $word';
    }
  }

  @override
  Future<void> unload() async {
    unloads++;
    loaded = false;
  }

  @override
  Future<void> dispose() async => loaded = false;
}

class _FakeJob implements AnswerCommentJob {
  _FakeJob(this._done, this._cancel);

  final Completer<List<String>?> _done;
  final void Function() _cancel;

  @override
  Future<List<String>?> get result => _done.future;

  @override
  void cancel() => _cancel();
}
