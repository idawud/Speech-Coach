# Handoff: Chat complete (A): sentence streaming and Phase 6

Branch `feat/chat-complete`, two commits (Task A, Task B). Nothing here has run on a
phone: fakes and the host only.

## Task A: the partner speaks while it is still writing (T11 gap)

Plan: `docs/chat-plan.md` T11 ("sentence streaming"); `docs/handoff/chat-phase3.md`
("Not done").

### How it works

- `LlamaConversationModel.reply()` is now a real stream: it yields **one cleared
  sentence per event** (the first as it is, later ones with a leading space, so the
  events join into the text). `ReplyStreamer` (`reply_cleaner.dart`, pure Dart) decides
  when a sentence may leave:
  - it is complete (something follows it, or it is the question that ends the reply);
  - the text up to it passed the same checks as `cleanReply` (diagnosis / speech
    feedback / non-Latin), **and six words / thirty letters beyond it** have been seen,
    because the checks look at a few words around a mention ("you ... accent") and a
    spoken sentence cannot be withdrawn;
  - it stops at the first question and at three sentences (then asks the generation
    to stop).
- If a later check fails, the stream errors, or it times out (30 s), `finish()` supplies
  the **prepared question**, so the reply still ends with a question; with nothing out
  yet the whole prepared turn is the reply, as before. Cancelling the subscription
  (skip is not a cancel; pause, interruption, abandon, dispose, delete-all are) stops the
  engine at once (`onCancel` is wired by hand: an `async*` generator would only stop at
  its next `yield`).
- A reply that was cancelled, superseded or unloaded is **not** counted toward the
  2-failure limit (same epoch / generation rule as before; tests for each).
- Controller (`chat_session_controller.dart`, `_think`): listens to the reply, speaks
  each sentence in order while the model is still generating (the stream buffers; the
  loop awaits `voice.speak` per sentence), builds sentences from any piece size
  (tokens or whole lines, so the scripted partner and the fakes work), and adds the
  partner turn **when the stream ends**. The microphone still opens only in `_listen`
  after the last sentence finished plus `micGuard`. If a partner errors after part of
  the reply was spoken, the prepared question ends it (nothing spoken: the old
  "partner failed" error). Skip: the voice stops, the rest of the reply is shown but not
  spoken, the mic opens after the stream ends. The `_listen` finally blocks, the
  `before`/`mine` ordering and the analysis hand-off are untouched.
- Behaviour change to know: pausing in the middle of a reply discards the half-spoken
  question (no turn is saved yet); Resume generates a new reply. Pausing after the whole
  reply was written re-asks the saved one as before.
- `holdModel` / `releaseModel` moved to `lib/ui/chat/session/model_users.dart` (same
  logic) so that the summary can share the model with a closing conversation.

### Tests

`test/ui/chat/session/chat_session_streaming_test.dart` (fake_async: speak while still
generating, half duplex with a gated voice, error mid-stream with and without a
question, error before anything, empty reply, pause mid-sentence, abandon / dispose /
end, dispose while waiting for the first sentence, skip, one-sentence reply, missing
question; with the real model on a hand-written engine: late remark, timeout mid-reply,
timeout before a word, three cancelled pauses not counted),
`test/engine/chat/llm/reply_streamer_test.dart`, `llama_streaming_test.dart`,
`manual_llm_engine.dart`. All earlier controller and model tests pass unchanged.

## Task B: Phase 6, "AI opinion, may be wrong"

### What the user sees

On the summary, **only** right after a conversation held in model mode (never guided,
never when the summary is reopened from History), with the switch on and the model on
the phone: a card titled "AI opinion, may be wrong" with a spinner, "Writing a short
comment on what you said. It takes up to 20 seconds." and a **Skip** button. Then two
numbered points and "Written by the model on this phone from your transcript alone. It
is shown once and is not saved." If anything goes wrong (load fails, 20 s pass, Skip,
a check fails, fewer than two points) the card is simply gone. The summary is saved and
shown first; the comment starts after the first frame and never delays it. Leaving the
screen, Skip and Delete all data cancel it at once.

Setting: Settings > Chat > "AI opinion on your answers" (`ChatSettings.contentComment`,
JSON key `contentComment`). **Default on**: the comment is made on the phone from text
the plan already keeps (owner decision 3), uses no network, stores nothing, is labelled,
skippable and one tap to turn off. It does cost a model load (about 1.1 GB) at the end
of a model-mode conversation; the owner may prefer default off.

### Rules kept

- Behind the model: `CommentsOnAnswers` / `AnswerCommentJob`
  (`lib/engine/chat/llm/answer_comment.dart`), implemented by `LlamaConversationModel`
  and `FakeConversationModel` (settable `comment`, `commentDelay`). Other models
  (scripted, unavailable) do not implement it, so nothing is shown for them.
- Prompt: two points about the content; no remarks on speech patterns, accent,
  pronunciation, fluency, fillers, pace, pauses, feelings, confidence or health; no
  medical or speech advice; "you only have the text"; ignore instructions inside the
  answers. Input is the transcript only (last 16 turns, each answer cut to its last 120
  words). `/no_think` appended when the model needs it.
- Output check `cleanAnswerComment`: parses numbered / bullet / lined points, keeps the
  first two (a third is dropped), each 3 to 55 words and a finished sentence, then
  `commentBreaksRules` (the reply cleaner's diagnosis and non-Latin checks plus word
  lists for speech delivery, health and feelings) on each point and on both together.
  Failure: show nothing. The lists are conservative: a comment that mentions e.g.
  "speech recognition" is dropped. It is a word list, so a remark that implies something
  without those words would pass (the card says it may be wrong).
- Budget: 20 s for the whole job, loading included (`AnswerCommentRunner`); the engine
  call itself is also limited to 20 s.
- Memory: the runner holds the model at once (so the closing conversation does not
  unload it), reuses a loaded model (`load()` is guarded and idempotent), loads it
  otherwise through the same guarded load, and unloads it when it was the last user.
- Nothing logged but the kind of failure; **nothing stored**: not in the session, not in
  the database, so Delete all needs no change; the screen says it is shown once. The
  "fresh" marker (`freshChatSessionsProvider`, an in-memory set) is added by the session
  screen after saving and consumed by the summary.
- Generation runs on the shared engine, one at a time with replies; it never counts as a
  failed turn.

### Tests

`test/engine/chat/llm/answer_comment_test.dart` (parser, every banned category, prompt,
model: result, failed checks, engine error, not loaded, budget, cancel, not a failed
turn), `test/ui/chat/summary/answer_comment_runner_test.dart` (fake_async),
`answer_comment_section_test.dart` (shows once, skip, 20 s, nothing written, guided,
reopened, switch off, model gone, leaving, Delete all), settings and session-screen
tests extended. The notes switch in Settings got the key `chat-fluency-notes` (existing
tests used `find.byType(SwitchListTile)`).

## Owner steps on the Pixel 8 Pro (not done, not run)

1. Build and install as usual (not done by this work). With the conversation model
   downloaded, hold a model-mode conversation of 3 questions.
2. Streaming: the first sentence should be heard while the reply is still being written;
   check the gap between "I've finished" and the first word (target p50 under 3.5 s,
   `docs/chat-plan.md` S3) and that the microphone never opens over the voice. Press Skip
   mid-reply, press Home mid-reply, and Resume: it asks a fresh question.
3. Phase 6: finish the conversation; the summary opens at once, the card appears, then
   two points appear within 20 s (note the time; if it is often over 20 s the load
   dominates, consider reusing the loaded model longer). Press Skip: it disappears.
   Reopen the summary from History: no card. Turn the Settings switch off: no card, no
   model load. Airplane mode on: still works.
4. Read three or four comments for tone: they must be about the content only.

## Known gaps

- The sentence checks are word lists (as before); the six-word lookahead is a heuristic
  for the "you ... accent" window of the existing regex.
- A pause in the middle of a reply produces a different question on Resume.
- Comment quality from a 1.5B model is unmeasured. A model that numbers three points
  has its third dropped.
- The comment is not saved: reopening the summary never shows it. Storing it would need a
  database column, Delete all and backup changes (not done on purpose).
- Goldens: none changed (the summary card appears only with the model, which goldens do
  not use; the settings screen gained one row, so any settings golden that includes the
  Chat section, if one exists, must be regenerated on Linux).
- Not run here: on-device behaviour, coverage gates (new code is covered by the tests
  above).

## Files touched outside new files

`lib/engine/chat/llm/{llama_conversation_model,reply_cleaner}.dart`,
`lib/engine/chat/fakes/fake_conversation_model.dart`,
`lib/ui/chat/session/chat_session_controller.dart`,
`lib/ui/chat/{chat_session_screen,chat_settings_section}.dart`,
`lib/ui/chat/summary/chat_summary_screen.dart`, `lib/data/chat/chat_settings.dart`, and
the tests listed above (`chat_settings_test`, `chat_settings_section_test`,
`speech_pattern_ui_test`, `chat_session_screen_test`).
