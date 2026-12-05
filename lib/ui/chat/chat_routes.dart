/// Paths of the Chat tab, until `AppRoutes.chat`, `chatSession` and `chatSummary` are
/// added to the contracts (see docs/contract-requests/chat.md).
library;

/// The Chat tab (the chat home).
const String chatPath = '/chat';

/// A conversation, full screen, outside the tab shell.
const String chatSessionPath = '/chat-session';

/// The summary of the saved session [id].
String chatSummaryPath(int id) => '$chatPath/summary/$id';
