import '../chat_errors.dart';
import '../llm/conversation_model.dart';

/// [ConversationModel] that says its [replies] in order, then starts again.
class FakeConversationModel implements ConversationModel {
  /// Creates the fake.
  FakeConversationModel({
    this.available = true,
    this.replies = const [
      'I see. What would you recommend, and why?',
      "Understood. What's the biggest risk?",
    ],
  });

  /// Returned by [isAvailable]; [load] throws when false.
  bool available;

  /// What it says.
  final List<String> replies;

  /// Every context [reply] was asked about.
  final List<ConversationContext> asked = [];

  /// Whether [load] has succeeded since the last [unload].
  bool loaded = false;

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
  Future<void> unload() async => loaded = false;

  @override
  Future<void> dispose() async => loaded = false;
}
