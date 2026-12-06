/// The conversation partner backed by a language model on the phone. No widgets.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../chat_errors.dart';
import 'answer_comment.dart';
import 'conversation_model.dart';
import 'llm_engine.dart';
import 'prompts.dart';
import 'reply_cleaner.dart';
import 'scripted_conversation_model.dart';

/// Longest time a reply may take, first word to last.
const Duration defaultReplyTimeout = Duration(seconds: 30);

/// Longest time loading may take.
const Duration defaultLoadTimeout = Duration(seconds: 60);

/// Failed replies in a row after which the model is left alone for the rest of the
/// conversation.
const int maxFailuresInARow = 2;

/// A model that falls back to the prepared questions of the conversation it is in.
abstract interface class AcceptsGuidedFallback {
  /// Sets the prepared partner that supplies the opener, the probes and every
  /// fallback turn. Called before each conversation.
  void attachGuided(ConversationModel guided);
}

/// [ConversationModel] that asks a language model for each question and falls back
/// to [scripted] for any turn the model cannot answer: it fails, it takes longer
/// than [replyTimeout], or its reply is not fit to be spoken (see [cleanReply]).
///
/// The first line of a conversation is the topic's own opener, which [scripted]
/// supplies. After [maxFailuresInARow] failed turns in a row the model is not asked
/// again until [load] runs.
class LlamaConversationModel
    implements ConversationModel, AcceptsGuidedFallback, CommentsOnAnswers {
  /// Creates the model. [locate] gives the model file, or null when it is not on the
  /// phone. [createEngine] makes the engine each [load] uses. [scripted] is replaced by
  /// [attachGuided] for each conversation.
  LlamaConversationModel({
    required this.modelId,
    required this.locate,
    required this.createEngine,
    ConversationModel? scripted,
    this.sampling = const LlmSampling(),
    this.replyTimeout = defaultReplyTimeout,
    this.loadTimeout = defaultLoadTimeout,
    this.noThink = false,
  }) : scripted = scripted ?? ScriptedConversationModel(const []);

  /// The id saved with a session.
  final String modelId;

  /// The path of the model file, or null.
  final Future<String?> Function() locate;

  /// Makes an engine.
  final LlmEngine Function() createEngine;

  /// Supplies the opener, the probes and every fallback turn.
  ConversationModel scripted;

  @override
  void attachGuided(ConversationModel guided) => scripted = guided;

  /// How the next words are picked.
  final LlmSampling sampling;

  /// See [defaultReplyTimeout].
  final Duration replyTimeout;

  /// See [defaultLoadTimeout].
  final Duration loadTimeout;

  /// Whether the prompt asks the model not to write out its reasoning.
  final bool noThink;

  LlmEngine? _engine;
  Future<void>? _loading;
  LlmEngine? _opening;

  /// Bumped by [unload]: a load or a reply that began earlier is abandoned.
  int _epoch = 0;

  /// Bumped by every reply that asks the engine; an older one was superseded.
  int _generation = 0;
  int _failures = 0;
  Future<void> _previous = Future<void>.value();

  /// Turns answered by [scripted] since [load], for the session record and tests.
  int fallbackTurns = 0;

  @override
  String get id => modelId;

  @override
  Future<bool> isAvailable() async => await locate() != null;

  /// Loads the model; calls made while it is loading share that one load.
  @override
  Future<void> load() {
    if (_engine != null) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    final epoch = _epoch;
    final path = await locate();
    if (path == null) {
      throw const ChatModelException(
        'The conversation model is not on this phone.',
      );
    }
    final engine = _opening = createEngine();
    try {
      await engine.load(path).timeout(loadTimeout);
      if (epoch != _epoch) throw StateError('Unloaded while loading.');
    } on Object catch (e) {
      debugPrint('Chat: the conversation model did not load ($e).');
      // A load that is only late is freed by the engine when it arrives.
      await _quietly(engine.unload);
      throw const ChatModelException(
        "The conversation model couldn't be loaded.",
      );
    } finally {
      if (identical(_opening, engine)) _opening = null;
    }
    _engine = engine;
    _failures = 0;
    fallbackTurns = 0;
  }

  /// The reply, one cleared sentence at a time, as it is written. Every sentence has
  /// passed the checks of [ReplyStreamer] before it is let out, because a sentence
  /// that has been spoken cannot be taken back. The first sentence of the reply is
  /// the whole sentence, later ones start with a space, so that the pieces join into
  /// the text. Cancelling the subscription stops the generation at once.
  @override
  Stream<String> reply(ConversationContext ctx) {
    final run = _ReplyRun();
    late final StreamController<String> out;
    out = StreamController<String>(
      onListen: () => unawaited(_replyInto(ctx, out, run)),
      onCancel: run.cancel,
    );
    return out.stream;
  }

  Future<String> _scriptedText(ConversationContext ctx) =>
      scripted.reply(ctx).join();

  Future<void> _replyInto(
    ConversationContext ctx,
    StreamController<String> out,
    _ReplyRun run,
  ) async {
    var said = 0;
    void say(Iterable<String> sentences) {
      for (final s in sentences) {
        if (run.cancelled || out.isClosed) return;
        out.add(said++ == 0 ? s : ' $s');
      }
    }

    try {
      await _replySentences(ctx, run, say);
    } on Object catch (e) {
      debugPrint('Chat: the reply failed (${e.runtimeType}).');
      if (!run.cancelled && said == 0) {
        // Nothing was said: the prepared turn takes over.
        say(sentencesOf(await _fallback(ctx)));
      }
    } finally {
      run.finish();
      if (!out.isClosed) unawaited(out.close());
    }
  }

  Future<void> _replySentences(
    ConversationContext ctx,
    _ReplyRun run,
    void Function(Iterable<String>) say,
  ) async {
    final engine = _engine;
    // The opener is the topic's own; nothing was said yet to react to.
    if (ctx.history.isEmpty) {
      say(sentencesOf(await _scriptedText(ctx)));
      return;
    }
    if (engine == null || _failures >= maxFailuresInARow) {
      say(sentencesOf(await _fallback(ctx)));
      return;
    }
    final epoch = _epoch;
    final generation = ++_generation;
    final streamer = ReplyStreamer();
    var failed = false;
    try {
      await _generate(
        engine,
        buildMessages(ctx, noThink: noThink),
        sampling,
        replyTimeout,
        run,
        (delta) {
          say(streamer.add(delta));
          // Nothing more is wanted after the first question or the third sentence.
          return streamer.isClosed || streamer.rawEndsWithQuestion;
        },
      );
    } on Object catch (e) {
      // Only the kind of failure: the reply itself holds what the user said.
      debugPrint(
        'Chat: the conversation model failed a turn (${e.runtimeType}).',
      );
      failed = true;
    }
    // Cancelled by the listener: nothing more is said and nothing is counted.
    if (run.cancelled) return;
    // Every spoken reply ends with a question: the prepared one if the model's own
    // did not survive the cleaning.
    final end = streamer.finish(
      probe: await _scriptedText(ctx),
      failed: failed,
    );
    if (run.cancelled) return;
    say(end.sentences);
    if (end.usable) {
      // A newer or an unloaded reply is not this one's business.
      if (epoch == _epoch && generation == _generation) _failures = 0;
      return;
    }
    fallbackTurns++;
    // A reply that was superseded or unloaded is not the model's fault.
    if (epoch == _epoch && generation == _generation) _failures++;
  }

  /// Writes the comment on the answers (Phase 6). The engine is shared with the
  /// replies, one generation at a time; this never counts as a failed turn and never
  /// throws: a model that is not loaded, fails, is cancelled or writes something that
  /// fails the checks gives null.
  @override
  AnswerCommentJob commentOnAnswers({
    required String topicTitle,
    required List<ChatTurn> turns,
  }) {
    final run = _ReplyRun();
    final result = _comment(topicTitle, turns, run);
    return _CommentJob(result, run);
  }

  Future<List<String>?> _comment(
    String topicTitle,
    List<ChatTurn> turns,
    _ReplyRun run,
  ) async {
    final engine = _engine;
    if (engine == null) return null;
    final raw = StringBuffer();
    try {
      await _generate(
        engine,
        buildCommentMessages(topicTitle, turns, noThink: noThink),
        answerCommentSampling,
        answerCommentBudget,
        run,
        (delta) {
          raw.write(delta);
          return false;
        },
      );
    } on Object catch (e) {
      debugPrint('Chat: the comment failed (${e.runtimeType}).');
      return null;
    } finally {
      run.finish();
    }
    if (run.cancelled) return null;
    return cleanAnswerComment(raw.toString());
  }

  Future<String> _fallback(ConversationContext ctx) {
    fallbackTurns++;
    return _scriptedText(ctx);
  }

  /// Feeds the engine's text to [onDelta] as it is written, until it returns true
  /// (enough), the engine ends, [replyTimeout] passes (throws) or [run] is
  /// cancelled. One generation at a time; an abandoned one is cut short first.
  Future<void> _generate(
    LlmEngine engine,
    List<LlmMessage> messages,
    LlmSampling sampling,
    Duration replyTimeout,
    _ReplyRun run,
    bool Function(String delta) onDelta,
  ) async {
    final before = _previous;
    final mine = Completer<void>();
    _previous = mine.future;
    final done = Completer<void>();
    unawaited(
      run.whenCancelled.then((_) {
        if (!done.isCompleted) done.complete();
      }),
    );
    StreamSubscription<String>? subscription;
    Timer? timer;
    var timedOut = false;
    try {
      await engine.cancel();
      // A listener that left while waiting never starts a generation.
      await Future.any<void>([before, run.whenCancelled]);
      if (run.cancelled) return;
      await before;
      if (run.cancelled) return;
      timer = Timer(replyTimeout, () {
        timedOut = true;
        if (!done.isCompleted) done.complete();
      });
      subscription = engine
          .generate(messages, sampling)
          .listen(
            (delta) {
              if (done.isCompleted) return;
              if (onDelta(delta)) done.complete();
            },
            onError: (Object e, StackTrace s) {
              if (!done.isCompleted) done.completeError(e, s);
            },
            onDone: () {
              if (!done.isCompleted) done.complete();
            },
          );
      await done.future;
      if (timedOut) {
        throw const ChatModelException('The model took too long');
      }
    } finally {
      timer?.cancel();
      // Only a generation that really started is stopped: the engine's cancel is
      // global, and while this one only waited, the one before it may be winding down.
      if (subscription != null) {
        // The engine first (that ends its stream), then the subscription: some
        // streams only finish cancelling once they have ended.
        await _quietly(engine.cancel);
        try {
          await subscription.cancel().timeout(const Duration(seconds: 5));
        } on Object catch (e) {
          debugPrint('Chat: the conversation model could not stop ($e).');
        }
      }
      // The next generation starts only after the one before this has let go too.
      unawaited(before.whenComplete(mine.complete));
    }
  }

  static Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (e) {
      debugPrint('Chat: the conversation model could not stop ($e).');
    }
  }

  @override
  Future<void> unload() async {
    _epoch++;
    final engine = _engine;
    final opening = _opening;
    _engine = null;
    // An engine still loading is told to free itself when it arrives.
    if (opening != null) await _quietly(opening.unload);
    if (engine == null) return;
    await _quietly(engine.cancel);
    await _quietly(engine.unload);
  }

  @override
  Future<void> dispose() => unload();
}

/// One call of [LlamaConversationModel.reply]; cancelled when its listener leaves.
class _ReplyRun {
  final _cancelled = Completer<void>();
  final _finished = Completer<void>();

  bool get cancelled => _cancelled.isCompleted;

  Future<void> get whenCancelled => _cancelled.future;

  /// The listener has left: stop at once. Completes when the run has let go of the
  /// engine.
  Future<void> cancel() {
    if (!_cancelled.isCompleted) _cancelled.complete();
    return _finished.future;
  }

  void finish() {
    if (!_finished.isCompleted) _finished.complete();
  }
}

class _CommentJob implements AnswerCommentJob {
  _CommentJob(this.result, this._run);

  @override
  final Future<List<String>?> result;

  final _ReplyRun _run;

  @override
  void cancel() => _run.cancel().ignore();
}
