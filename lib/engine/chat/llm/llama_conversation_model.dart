/// The conversation partner backed by a language model on the phone. No widgets.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../chat_errors.dart';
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
    implements ConversationModel, AcceptsGuidedFallback {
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

  @override
  Stream<String> reply(ConversationContext ctx) =>
      Stream.fromFuture(_replyText(ctx)).expand(
        (text) => [
          for (final (i, s) in sentencesOf(text).indexed) i == 0 ? s : ' $s',
        ],
      );

  Future<String> _scriptedText(ConversationContext ctx) =>
      scripted.reply(ctx).join();

  Future<String> _replyText(ConversationContext ctx) async {
    final engine = _engine;
    // The opener is the topic's own; nothing was said yet to react to.
    if (ctx.history.isEmpty) return _scriptedText(ctx);
    if (engine == null || _failures >= maxFailuresInARow) {
      return _fallback(ctx);
    }
    final epoch = _epoch;
    final generation = ++_generation;
    try {
      final raw = await _generate(engine, ctx);
      // Every spoken reply ends with a question: the prepared one if the model's
      // own did not survive the cleaning.
      final text = cleanReply(raw, probe: await _scriptedText(ctx));
      if (text == null || !text.contains('?')) {
        throw const ChatModelException('Unusable reply');
      }
      _failures = 0;
      return text;
    } on Object catch (e) {
      // Only the kind of failure: the reply itself holds what the user said.
      debugPrint(
        'Chat: the conversation model failed a turn (${e.runtimeType}).',
      );
      // A reply that was cancelled, superseded or unloaded is not the model's fault.
      if (epoch == _epoch && generation == _generation) _failures++;
      return _fallback(ctx);
    }
  }

  Future<String> _fallback(ConversationContext ctx) {
    fallbackTurns++;
    return _scriptedText(ctx);
  }

  /// Raw text of one reply. Stops the engine at the first question (the last thing
  /// asked for), at [LlmSampling.maxTokens] and after [replyTimeout].
  Future<String> _generate(LlmEngine engine, ConversationContext ctx) async {
    // One generation at a time; an abandoned one is cut short first.
    final before = _previous;
    final mine = Completer<void>();
    _previous = mine.future;
    await engine.cancel();
    await before;
    final raw = StringBuffer();
    final done = Completer<void>();
    var timedOut = false;
    StreamSubscription<String>? subscription;
    final timer = Timer(replyTimeout, () {
      timedOut = true;
      if (!done.isCompleted) done.complete();
    });
    try {
      subscription = engine
          .generate(buildMessages(ctx, noThink: noThink), sampling)
          .listen(
            (delta) {
              raw.write(delta);
              if (_endsWithQuestion(raw.toString()) && !done.isCompleted) {
                done.complete();
              }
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
      return raw.toString();
    } finally {
      timer.cancel();
      await subscription?.cancel();
      await _quietly(engine.cancel);
      mine.complete();
    }
  }

  static final RegExp _questionAtEnd = RegExp(r'\?["’”]*\s*$');

  /// Whether the text so far finishes with a question: nothing more is wanted.
  static bool _endsWithQuestion(String text) => _questionAtEnd.hasMatch(text);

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
