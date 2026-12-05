# Contract requests: chat

Nothing was changed in `lib/core/`. The Chat feature keeps its own interfaces, route
constants and storage (like Coach and Dictionary). Requests for a later PR:

1. `AppRoutes.chat = '/chat'`, `AppRoutes.chatSession = '/chat-session'` and
   `AppRoutes.chatSummary(id)` (`'/chat/summary/<id>'`). Today they live in
   `lib/ui/chat/chat_routes.dart`.
2. `ProgressBackup` could carry chat sessions (with their turns and metrics) and the
   chat settings, so export and import keep them. Today they are not backed up.
3. `ProgressRepository.deleteAll` (or a shared "delete everything" hook) should cover
   chat data. Until then `SettingsScreen` has to clear the chat database, store and
   clips itself (task T10 in `docs/chat-plan.md`).
