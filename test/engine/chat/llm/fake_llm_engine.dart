import 'dart:async';

import 'package:speech_coach/engine/chat/llm/llm_engine.dart';

/// [LlmEngine] that says [deltas], then ends (or [hang]s, or fails).
class FakeLlmEngine implements LlmEngine {
  FakeLlmEngine({
    this.deltas = const ['Fine.', ' Why?'],
    this.failLoad = false,
    this.failGenerate = false,
    this.hang = false,
    this.loadDelay,
  });

  List<String> deltas;
  bool failLoad;
  bool failGenerate;

  /// Never produces anything, until cancelled.
  bool hang;
  Duration? loadDelay;

  final prompts = <List<LlmMessage>>[];
  final loadedPaths = <String>[];
  var loadCalls = 0;
  var cancels = 0;
  StreamController<String>? _active;
  var unloads = 0;
  var delivered = 0;
  bool loaded = false;

  @override
  Future<void> load(String modelPath) async {
    loadCalls++;
    if (loadDelay != null) await Future<void>.delayed(loadDelay!);
    if (failLoad) throw StateError('no memory');
    loadedPaths.add(modelPath);
    loaded = true;
  }

  @override
  Stream<String> generate(List<LlmMessage> messages, LlmSampling sampling) {
    prompts.add(messages);
    late StreamController<String> controller;
    var cancelled = false;
    controller = StreamController<String>(
      onListen: () async {
        if (failGenerate) {
          controller.addError(StateError('boom'));
          await controller.close();
          return;
        }
        if (hang) return;
        for (final d in deltas) {
          await Future<void>.delayed(Duration.zero);
          if (cancelled || controller.isClosed) return;
          delivered++;
          controller.add(d);
        }
        if (!cancelled && !controller.isClosed) await controller.close();
      },
      onCancel: () => cancelled = true,
    );
    _active = controller;
    return controller.stream;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    // A cancelled generation ends, as the real engine's does.
    final active = _active;
    _active = null;
    if (active != null && !active.isClosed) await active.close();
  }

  @override
  Future<void> unload() async {
    unloads++;
    loaded = false;
  }
}
