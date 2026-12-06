/// The text generator under the conversation model. Pure Dart.
///
/// The app binds `LlamadartLlmEngine`; tests bind a fake.
library;

/// Who said a message in the prompt.
enum LlmRole {
  /// The instructions.
  system,

  /// The person practising.
  user,

  /// The partner.
  assistant,
}

/// One message in the prompt.
class LlmMessage {
  /// Creates a message.
  const LlmMessage(this.role, this.text);

  /// Who said it.
  final LlmRole role;

  /// What was said.
  final String text;

  @override
  String toString() => '${role.name}: $text';
}

/// How the next words are picked (docs/chat-plan.md, "LLM settings").
class LlmSampling {
  /// Creates the settings.
  const LlmSampling({
    this.temperature = 0.7,
    this.topP = 0.8,
    this.topK = 20,
    this.repeatPenalty = 1.05,
    this.maxTokens = 96,
  });

  /// Randomness.
  final double temperature;

  /// Nucleus size.
  final double topP;

  /// Candidates considered.
  final int topK;

  /// Penalty for repeating.
  final double repeatPenalty;

  /// Longest reply, in tokens.
  final int maxTokens;
}

/// Context window the model is loaded with.
const int llmContextSize = 4096;

/// Runs one model file on the CPU.
abstract interface class LlmEngine {
  /// Loads the model at [modelPath]. Throws when it cannot.
  Future<void> load(String modelPath);

  /// The reply to [messages], as text deltas. Cancelling the subscription or
  /// calling [cancel] stops the generation.
  Stream<String> generate(List<LlmMessage> messages, LlmSampling sampling);

  /// Stops a running generation, if any.
  Future<void> cancel();

  /// Frees the model's memory; [load] may be called again.
  Future<void> unload();
}
