// coverage:ignore-file
/// [LlmEngine] on llamadart (MIT), llama.cpp on the CPU. Needs the native library,
/// so it is exercised only on a phone (`integration_test/chat/`).
library;

import 'package:llamadart/llamadart.dart';

import '../chat_errors.dart';
import 'guarded_load.dart';
import 'llm_engine.dart';

/// Threads for generation: the big and medium cores of a current phone.
const int llmThreads = 4;

/// The loaded model.
class LlamadartLlmEngine implements LlmEngine {
  /// Creates an engine with nothing loaded.
  LlamadartLlmEngine();

  /// A model whose opening finishes after [unload] is disposed on arrival.
  final _held = GuardedLoad<LlamaEngine>(close: (e) => e.dispose());

  @override
  Future<void> load(String modelPath) async {
    // No log output at all: it could hold the prompt.
    await LlamaLogging.configure();
    await _held.load(
      () => LlamaEngine.load(
        // A file path only: nothing is downloaded or opened over the network.
        LlamaModel(ModelSource.path(modelPath)),
        params: const ModelParams(
          contextSize: llmContextSize,
          device: ComputeDevice.cpu,
          numberOfThreads: llmThreads,
          numberOfThreadsBatch: llmThreads,
        ),
      ),
    );
  }

  @override
  Stream<String> generate(List<LlmMessage> messages, LlmSampling sampling) {
    final engine = _held.handle;
    if (engine == null) {
      return Stream.error(const ChatModelException('The model is not loaded.'));
    }
    return engine
        .create(
          [
            for (final m in messages)
              LlamaChatMessage.fromText(
                role: switch (m.role) {
                  LlmRole.system => LlamaChatRole.system,
                  LlmRole.user => LlamaChatRole.user,
                  LlmRole.assistant => LlamaChatRole.assistant,
                },
                text: m.text,
              ),
          ],
          params: GenerationParams(
            maxTokens: sampling.maxTokens,
            temp: sampling.temperature,
            topK: sampling.topK,
            topP: sampling.topP,
            penalty: sampling.repeatPenalty,
          ),
          enableThinking: false,
        )
        .map((chunk) => chunk.text);
  }

  @override
  Future<void> cancel() async => _held.handle?.cancelGeneration();

  @override
  Future<void> unload() => _held.unload();
}
