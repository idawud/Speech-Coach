import 'dart:async';

import 'package:speech_coach/engine/chat/llm/llm_engine.dart';

/// An engine whose text the test writes by hand.
class ManualLlmEngine implements LlmEngine {
  StreamController<String>? out;
  var cancels = 0;
  var generations = 0;
  var cancelCalls = 0;

  /// Makes the nth call of [cancel] (from 1) wait for the completer.
  final cancelGates = <int, Completer<void>>{};

  @override
  Future<void> load(String modelPath) async {}

  @override
  Stream<String> generate(List<LlmMessage> messages, LlmSampling sampling) {
    generations++;
    return (out = StreamController<String>()).stream;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    final gate = cancelGates[++cancelCalls];
    final active = out;
    out = null;
    if (active != null && !active.isClosed) unawaited(active.close());
    await gate?.future;
  }

  @override
  Future<void> unload() async {}

  void write(String text) => out!.add(text);

  void fail() => out!.addError(StateError('boom'));

  Future<void> end() => out!.close();
}
