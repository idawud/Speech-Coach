# Contract requests: chat

Nothing was changed in `lib/core/`. The Chat feature keeps its own interfaces, route
constants and storage (like Coach and Dictionary). Requests for a later PR:

1. `AppRoutes.chat = '/chat'`, `AppRoutes.chatSession = '/chat-session'` and
   `AppRoutes.chatSummary(id)` (`'/chat/summary/<id>'`). Today they live in
   `lib/ui/chat/chat_routes.dart`.
2. **Done (2026-12-06, additive).** `ProgressBackup` carries chat sessions (with their
   turns and figures, never audio) in one new optional field, `chat`, with no schema
   bump (an older app ignores it; an old file has none). It is written and read by
   `lib/data/chat/chat_backup.dart`, called from Settings around the frozen
   `ProgressRepository` (whose interface did not change). A file with a `chat` section
   replaces the saved conversations (as an import replaces everything else); a file
   without one leaves them alone; a section from a newer app is ignored. The Chat
   settings are not backed up. `ChatRepository.replaceAll` was added (Chat's own
   interface).
3. `ProgressRepository.deleteAll` (or a shared "delete everything" hook) should cover
   chat data. Until then `SettingsScreen` clears the chat database, store and clip
   folder (`<app support>/chat_clips`) itself.
4. **Dropped.** There is no request 4 for Chat: it was folded into 2 (the backup
   section) and 3 (Delete all, done by Settings), and nothing more is needed.
