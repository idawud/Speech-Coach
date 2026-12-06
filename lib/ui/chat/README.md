# Chat

A spoken, half-duplex conversation on an engineering topic, then a summary of what to
work on. Plan: `docs/chat-plan.md`. Handoff: `docs/handoff/chat.md`.

| Path | What is there |
| --- | --- |
| `chat_screen.dart` | Chat home: model cards, topic, partner, length, Start, history |
| `chat_session_screen.dart` | The conversation: one view per phase, End and Back |
| `session/chat_session_controller.dart` | The conversation itself, with no widgets: speak, record, recognise, discard the clip |
| `session/keep_screen_on.dart` | Keeps the screen on (Android), only while a conversation runs |
| `session/pause_card.dart` | The words and card for each pause reason (`PauseReason`) |
| `session/session_registry.dart` | Open conversations, stopped before Delete all data |
| `download_wording.dart` | What the model card says about a Wi-Fi wait or a part download |
| `../../engine/chat/device/` | Audio focus, calls, headsets: events, the pure `InterruptionMachine`, `LongSessionGuard`, the Android channel |
| `summary/` | What is saved (`session_record`), the summary screen, the underlining |
| `chat_ui_providers.dart` | Which transcriber, partner, model store and recorder are used |

Rules that tests enforce: the microphone opens only after the partner has finished
speaking plus 250 ms; every clip is discarded, also on pause, error and leaving, and Chat's own clip folder
is emptied at start-up to catch what a crash left; only
text and figures are saved; links open only on tap.
