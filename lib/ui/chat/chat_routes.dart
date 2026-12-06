/// Paths and route arguments of the Chat tab, until `AppRoutes.chat`, `chatSession`
/// and `chatSummary` are added to the contracts (see docs/contract-requests/chat.md).
library;

import '../../data/chat/chat_records.dart';
import '../../engine/chat/llm/conversation_model.dart';

/// The Chat tab (the chat home).
const String chatPath = '/chat';

/// A conversation, full screen, outside the tab shell. `extra`: [ChatSessionArgs].
const String chatSessionPath = '/chat-session';

/// Route pattern of [chatSummaryPath].
const String chatSummaryRoute = '$chatPath/summary/:id';

/// What the speech-pattern notes are and are not, and where to get help.
const String chatSpeechHelpPath = '$chatPath/speech-help';

/// The summary of the saved session [id].
String chatSummaryPath(int id) => '$chatPath/summary/$id';

/// What to talk about, for [chatSessionPath].
class ChatSessionArgs {
  /// Creates the arguments. [topicId] and [topicBrief] are null for the user's own
  /// topic.
  const ChatSessionArgs({
    this.topicId,
    required this.topicTitle,
    this.topicBrief,
    required this.persona,
    required this.questions,
    required this.mode,
  });

  /// `ChatTopic.id`, or null.
  final String? topicId;

  /// Name of the topic.
  final String topicTitle;

  /// The situation behind it.
  final String? topicBrief;

  /// The partner.
  final Persona persona;

  /// How many questions to ask.
  final int questions;

  /// Where the questions come from.
  final ChatMode mode;
}
