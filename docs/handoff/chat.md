# Handoff: Chat tab

Plan: `docs/chat-plan.md`. Phase 1 (T1-T5, merged) and Phase 2 (T6-T10, branch
`feat/chat-phase2`) are built. Phases 3-6 are not. Spike results: `docs/chat-spike.md`.
Phase 3 (conversation model, device gating): `docs/handoff/chat-phase3.md`.
The Phase 1 sections below are as written then; where Phase 2 changed something, the
Phase 2 sections are right.

Phase 5 (speech patterns, behind a switch that is off): `docs/handoff/chat-phase5.md`.

## T1: navigation

- Tabs are now Home, Practise, Progress, Coach, Chat (4), Dictionary (5).
- Settings (with Licences under it) is a full-screen route, opened by the gear in
  Home's app bar and by the Dictionary's "daily notification" button (both push).
- Chat paths: `lib/ui/chat/chat_routes.dart`. `/chat` and `/chat/...` are gated
  until onboarding is done; `/chat-session` is not (like Read).
- Choice: "Delete all data" now goes to Home afterwards, which redirects to
  onboarding. Before, Settings was a tab, so the next tab tap did this; going back
  from a pushed Settings would not have.
- Edited outside the chat folders, as the plan lists or as its changes required:
  shell router, Home, Dictionary screen, Settings screen, their READMEs and tests,
  `integration_test/e2e/journey.dart` and
  `integration_test/W0-scaffold/app_smoke_test.dart` (both tapped a Settings tab).
- Home goldens (`home`, `home_empty`) need regenerating on Linux (new gear).

## T2: content

- `assets/content/chat/`: 48 topics (16 per category), 8 tips (one per measure that
  can be a priority), 15 resources (the 8 approved links, 7 technique cards). All
  text was written for this app. Not yet reviewed by a person.
- Parser `lib/data/chat/chat_content.dart` (with the six generic probes), loader and
  providers `chat_content_repository.dart`.
- Choices: one tip per measure (`pace` and `answerLength` cover both directions);
  resource `region` is `uk`, `global` or `any`; the "count your fillers on a replay"
  card says to use the phone's own recorder, because this app keeps no audio.

## T3: data

- `lib/data/chat/`: `ChatDatabase` (`chat.sqlite` in app support, schema v1),
  `ChatRepository` with `DriftChatRepository` and `InMemoryChatRepository`,
  `ChatSettings` in `chat_store.json`, providers in `chat_providers.dart`.
- Schema dump and helpers: `test/data/schemas/chat/` (`regenerate.sh` there).
- `lib/engine/chat/llm/conversation_model.dart` (the plan's interface) was added
  here because the database stores `Persona` and `ChatRole`.
- Choices: session ids are autoincrement integers; records are freezed classes
  (`ChatSessionRecord`, `ChatTurnRecord`) and the metrics stay JSON text in them;
  the database file is opened on first use, so the repository provider is
  synchronous; with fakes the providers use memory.
- "Delete all data" removes the conversations and Chat settings (pulled forward
  from T10); downloaded models stay. If that fails it says so and deletes nothing
  further. Export/import of Chat data is still T10.

## T4: analysis

- `lib/engine/chat/analysis/` (pure Dart): `tokens`, `lexicons`, `bands`, `metrics`
  (freezed + JSON), `metrics_calculator`, `priorities`.
- `lib/engine/chat/asr/speech_transcriber.dart` (the plan's interface) and
  `chat_errors.dart` (`ChatModelException`) were added here, as the calculator takes
  a `Transcript`.
- Point-first follows the corrected rule: "well" blocks only as the first word.
- How to use: `analyseSession(turns, partnerWords:)`, one `TurnInput` per user turn,
  with `speech` = `speechRegions()` of the segments (padding already removed; the
  engine does not import UI code), then `priorities(session)`.
- Choices where the plan is silent:
  - every token counts as a word, fillers included;
  - answers with no words are left out of all session figures;
  - pauses, long pauses and wpm are per summed answer span; overlapping speech
    regions are counted once; a pause of exactly 400 ms counts;
  - `talkShare` is the user's share of all words (`partnerWords` is passed in);
  - repetitions are scanned left to right, shortest first, so "the the the" is 2;
  - pace, long pauses and answer length are not judged when no speech was timed;
  - a measure that is "good" is never a priority, so there can be fewer than three.
- Timing: 200 turns in about 20 ms in the test VM (about 40-45 ms with coverage
  instrumentation).

## T5: chat home on fakes

- `/chat` (`chat_screen.dart`): both model cards, topic chips, partner, length, mode
  line, Start, past conversations, British voice banner. Settings has a Chat section
  (`chat_settings_section.dart`).
- **Start leads nowhere real.** `/chat-session` shows a placeholder saying
  conversations are not built yet; nothing is recorded or saved (T8).
- With real providers (not fakes) speech recognition is unavailable until phase 2,
  so Start is disabled and says why; the download button is disabled and says
  downloading is not available yet. The partner shows "Not available" until T11/T12.
- Added `ChatModelStore` (`lib/engine/chat/models/`), fakes in
  `lib/engine/chat/fakes/` (not `lib/core/fakes/`, which is frozen) and stand-ins in
  `lib/engine/chat/unavailable.dart`. Providers: `chat_ui_providers.dart`.
- Not here: the summary route (not registered) and opening a past conversation (T9).
- Auto-finish and speech-pattern notes are stored but nothing reads them yet.
- Choices: "Surprise me" is the default topic; "My topic" passes a title with no
  `topicId` or brief, so T8 must supply its opener and follow-ups; the microphone
  permission is asked on Start.
- `test/ui/progress/u4_harness.dart` binds a chat model store with nothing
  downloaded, so Settings tests keep one "Delete" button.
- Goldens to regenerate on Linux: `home`, `home_empty` (T1), `settings_phone`,
  `settings_tablet` (T5).

## Review fixes

- History now follows every write, not only the first (`chatChangesProvider` is
  gone; `chatHistoryProvider` listens to the repository).
- Words a minute, pauses a minute and mean answer length use only answers whose
  speech was timed.
- Settings changes go through `ChatSettingsRepository.update`, one at a time; both
  screens use `saveChatSettings` and report a failed save.
- Also: Start ignores a second tap; model download and delete failures show a
  message; screen reader labels; quotation apostrophes are dropped from words; no
  model status change is missed; the confidence example no longer uses a hedge;
  `tip-intensifiers` has its own technique card.
- No test of its own: `chatRepositoryProvider` now ignores a failing `close`.

## Known measurement limits (rules unchanged)

- Filler tokens also count as words, and a repeated filler as a repetition.
- "just", "might", "fairly", "a bit", "quite", "pretty", "at my", "when i", "the
  key", "the main" and a first-word "no" can give false positives.
- The moving-average type-token ratio runs across answer boundaries.


## Phase 2: guided conversation, end to end

### Read this first

- **Not run on a phone.** Nothing in Phase 2 has been tried on a device: microphone,
  voice, recognition speed, the screen staying on, or the new ONNX Runtime with Read.
- **Downloads fail until the owner publishes** the `chat-models-v1` release
  (`docs/chat-spike.md`), so a normal build cannot start a conversation yet.
- Spike S1 is prepared but not run; S2-S4 belong to later phases.

### Spike S0

`sherpa_onnx` 2.0.3 is in, `llamadart` is not (size). One `libonnxruntime.so`, now
1.28.2 instead of 1.23.2, also under Read scoring. Details in `docs/chat-spike.md`.

### T6: model store

- `assets/models/chat_manifest.json` (speech model only, 286,930,831 bytes),
  `ChatManifest`, `FileChatModelStore` (reuses A2's downloader), and
  `python -m tools.models.chat.fetch` which pins, downloads and verifies the files.
  `tools/ci/check_licences.py` checks the manifest. Privacy policy, store texts and
  install guide now name the second optional download.

### T7: speech recognition

- `lib/engine/chat/asr/`: `RegionSegmenter`, `SherpaSpeechTranscriber` (Moonshine in a
  worker isolate, 2 threads; live session and whole-clip fallback). Only durations are
  logged ("Chat ASR: ...").
- Tests: unit tests with a fake engine; `sherpa_host_test.dart` runs the real model on
  the repository's WAV fixtures and is skipped without the cached model (so in CI);
  `spike_s1_test.dart` scores the owner's recordings;
  `integration_test/chat/` is the device test (never run; do not run it on a phone
  whose app data matters).
- The free-space check asks `MainActivity` (channel `speech_coach/storage`); iOS has
  no answer, so there only the disk-full error is turned into that message.
- Recognition cannot wait for ever: 30 s per piece of audio and on close, 60 s to
  load; a worker that dies or gets stuck fails its calls and is replaced by the next
  `load()`.
- Spike build flags: `--dart-define=CHAT_SIDELOAD=true` takes the model from files
  pushed over USB; `--android-project-arg=chatSpike=true` installs beside the app.

### T8: the conversation

- `ScriptedConversationModel`: opener, follow-ups in order, a generic probe after
  every second one, closing line. A user's own topic gets a built-in opener and one
  follow-up, then the probes, so eight different questions exist.
- `ChatSessionController` and `ChatSessionScreen` (see `lib/ui/chat/README.md`).
- Chat has its own recorder, writing to `<app support>/chat_clips` (never the Read
  recordings folder). The folder is emptied when the Chat tab first builds, when a
  conversation starts and by "Delete all data".
- Choices where the plan is silent:
  - trailing silence is measured from the live voice detector and counts only after
    250 ms of speech; without live audio the recorder's fixed 2 s signal is used;
  - "paused" is triggered when the app is hidden, not by `inactive`, so pulling down
    notifications does not throw an answer away;
  - "End" appears after the first answer; an unfinished answer is not included;
  - the "didn't catch that" line is spoken but not saved;
  - `MainActivity.kt` gained a small channel that keeps the screen on during a
    conversation (a long answer would otherwise outlast the screen timeout). Nothing
    does this on iOS.

### T9: summary and history

- `lib/ui/chat/summary/`; route `/chat/summary/:id` (full screen); history opens it.
- Saved: topic, partner, mode, model ids, session and per-answer figures, the text and
  region timings. No audio. `flagsJson` stays empty (Phase 5), and there is no
  speech-pattern card yet, so the notes switch still does nothing.
- "Practise this topic again" uses the current number of questions; if recognition or
  the microphone is not available it goes to the Chat home instead.

### T10

- "Delete all data" removes conversations and Chat settings (built in Phase 1);
  downloaded models stay and have their own Delete in Settings.
- Licence rows, Licences page entries and texts were added in S0 and T6.
- Goldens to regenerate on Linux: `settings_phone`, `settings_tablet` (the test
  harness no longer claims a speech model is on the phone).

### Known gaps

- A clip left by a crash or a killed app is removed only when the user next opens the
  Chat tab, starts a conversation or uses "Delete all data" (Chat has no start-up
  hook of its own). A clip folder that cannot be emptied is only logged.
- A phone that fills up in the middle of a model download: A2's downloader
  (`lib/engine/runtime/model_downloader.dart`, not changed here) writes inside a
  stream callback, so that error is not caught there. The room is checked before
  starting, which makes this unlikely.
- Export and import do not include conversations (contract request 2).
- Calls and audio focus: only the app being hidden pauses a conversation. Bluetooth,
  calls and long sessions are Phase 4's device checklist.
- On the eSpeak fixture the live path hears "walked Tyler River" for "walked by the
  river"; see `docs/chat-spike.md`.
- iOS is not built. The microphone usage text should mention Chat before an iOS
  release.

Phase 4 (device checklist: audio focus, calls, headsets, long sessions, Wi-Fi wait, delete mid-session): see `docs/handoff/chat-phase4.md`.
