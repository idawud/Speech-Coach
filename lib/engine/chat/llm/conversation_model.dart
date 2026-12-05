/// The conversation partner. Pure Dart.
library;

/// Who said a turn.
enum ChatRole {
  /// The app.
  partner,

  /// The person practising.
  user,
}

/// One thing said in a conversation.
class ChatTurn {
  /// Creates a turn.
  const ChatTurn({required this.role, required this.text});

  /// Who said it.
  final ChatRole role;

  /// What was said.
  final String text;
}

/// Who the partner pretends to be.
enum Persona {
  /// A director who wants the bottom line.
  boardMember,

  /// Someone interviewing for a role.
  hiringManager,

  /// An interested peer.
  curiousColleague,
}

/// Everything a reply depends on.
class ConversationContext {
  /// Creates the context.
  const ConversationContext({
    required this.topicTitle,
    this.topicBrief,
    required this.persona,
    required this.history,
  });

  /// The topic.
  final String topicTitle;

  /// The situation behind it, if any.
  final String? topicBrief;

  /// The partner.
  final Persona persona;

  /// The turns so far, oldest first.
  final List<ChatTurn> history;
}

/// Produces the partner's next turn.
abstract interface class ConversationModel {
  /// Stable id saved with a session.
  String get id;

  /// Whether the model can be loaded on this phone now.
  Future<bool> isAvailable();

  /// Loads it. Throws `ChatModelException` when it cannot.
  Future<void> load();

  /// The next reply, as token deltas.
  Stream<String> reply(ConversationContext ctx);

  /// Frees the memory; [load] may be called again.
  Future<void> unload();

  /// Releases everything. The model must not be used afterwards.
  Future<void> dispose();
}
