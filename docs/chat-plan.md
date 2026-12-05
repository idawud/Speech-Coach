# Chat tab: build plan

A new "Chat" tab: a half-duplex voice conversation on an engineering/AI/STEM topic to improve executive speaking, followed by a summary of what to improve, how, and resources. Branch: `feat/chat`.

## Owner decisions (2026-12-05)

1. Approved: optional one-time model download over Wi-Fi (speech recognition and conversation model). Models are never bundled or committed.
2. Approved: Settings moves to a gear icon on Home; Chat takes its tab slot.
3. Transcript text is kept on the phone. Audio is never kept.
4. Speech-pattern notes are on by default, with an off switch.
5. Target phone: Google Pixel 8 Pro (Tensor G3, 12 GB RAM). It falls in the top "recommended" tier, so the spike measures there and Qwen2.5-1.5B is the expected default. Low-end gating is still built for other phones but cannot be tested on this one.

Still open until after the spike: what to do if the arm64 APK exceeds 150 MB; whether to accept a CC-BY speech model.

## Rules for the coder

- Follow `CLAUDE.md`, with the feature-local convention used by Coach and Dictionary: never edit `lib/core/`; own interfaces, providers, route constants and storage inside the feature.
- Folders: `lib/engine/chat/`, `lib/data/chat/`, `lib/ui/chat/`, tests mirroring them under `test/`. Small edits elsewhere only where a task lists them.
- `lib/engine/chat/analysis/` is pure Dart (no Flutter imports).
- UI uses theme tokens only. No network outside the chat model store.
- Write `docs/contract-requests/chat.md` (asks for `AppRoutes.chat`, `chatSession`, `chatSummary`; chat in `ProgressBackup` and `ProgressRepository.deleteAll`) and `docs/handoff/chat.md`.
- Never delete or skip a failing test. Goldens are Linux-only: do not generate them on Windows.

## Existing code to build on

- `lib/ui/shell/app_router.dart`: 6 branches today (Home, Practise, Progress, Coach, Dictionary, Settings).
- `lib/core/contracts/audio_recorder.dart` and `live_recognition.dart` (`LiveAudioSource`, `LiveAudioBlock{samples, speechProbabilities, speechChunkSamples=512}`). `FakeAudioRecorder` has no live source, so a whole-clip fallback is required.
- `lib/core/contracts/voice_service.dart`: `speak()` completes when speech ends.
- `lib/ui/coach/record/pace_stats.dart`: `speechRegions()`, `longPause`, `countWords`.
- `lib/data/coach/coach_store.dart`: `JsonFileCoachStore(fileName:)` for small settings.
- `lib/data/progress/progress_database.dart`: drift patterns (schema dumps in `test/data/schemas/`).
- `lib/engine/runtime/model_downloader.dart` (`FullModelDownloader`), `model_manifest.dart`, `network.dart`, `tier_advisor.dart`.
- `lib/ui/settings/settings_screen.dart` `_deleteAll()`.

## Architecture

Per turn: partner text spoken sentence by sentence → 250 ms guard → record → VAD regions transcribed as they close → turn ends on "I've finished", 3 s trailing silence (setting: off/2/3/4/6) or 180 s cap → next reply. No barge-in (the mic has echo cancellation off).

- Speech recognition: `sherpa_onnx` (Apache-2.0) with Moonshine base-en int8 (MIT). Fallbacks: Moonshine tiny-en; Whisper base/small.en; Moonshine on the existing `onnxruntime_v2`.
- Conversation model: `llamadart` (MIT), CPU, local file only. Candidates (Apache-2.0): Qwen2.5-1.5B-Instruct Q4_K_M (1.12 GB), Qwen3.5-0.8B (licence and GGUF unverified), Qwen3-1.7B self-quantised. Spike picks the largest that passes.
- Guided mode (`ScriptedConversationModel`) needs no LLM and is the fallback for any LLM failure.
- Models: separate `assets/models/chat_manifest.json` (`{release, files:[{name, kind:'asr'|'llm', model, url, sha256, size}]}`), GitHub Release `chat-models-v1`. `ModelFileEntry` only accepts light/full tiers: pass `ModelTier.full` as a documented placeholder.
- No pronunciation scoring in Chat (scoring against the recogniser's own transcript is circular).

## Screens and states

- **Chat home** `/chat` (tab index 4; Dictionary becomes 5): speech model card (not downloaded / downloading / waiting for Wi-Fi / cancel; Start disabled with reason), optional conversation partner card (recommended / may be slow / not available), mic permission denied and permanently denied (checked on Start), no-British-voice banner, topic chips (Software engineering, AI, Engineering & STEM, Surprise me, My topic), partner (Board member, Hiring manager, Curious colleague), questions 3/5/8 (default 5), mode line, Start, history list (date, topic, pace, fillers per 100 words).
- **Session** `/chat-session` (outside the shell, `extra: ChatSessionArgs`): phases preparing, partnerSpeaking (captions, Skip), listening (level, partial text, "I've finished", countdown), transcribing, thinking, paused (background/call: discard turn, re-ask), error (offer guided questions; speech recognition errors offer Back only). End asks "End and see your summary?"; Back asks "Leave without a summary?" and saves nothing. Empty turn: "Sorry, I didn't catch that. Could you say it again?", not counted; after 2 in a row, hint to hold the phone 20–30 cm away.
- **Summary** `/chat/summary/:id`: top 3 priorities with how-to and resource links, metric cards (value, band, icon + label), transcript with fillers/hedges/repetitions underlined plus legend, speech-pattern card (only above threshold), caveat "Counts come from automatic transcription on your phone and can be wrong.", "Practise this topic again", Done.
- **Settings:** chat model download/delete with sizes; auto-finish silence, questions per session, speech-pattern notes switch; Delete all data also clears chat.

## Interfaces

```dart
// lib/engine/chat/asr/speech_transcriber.dart
class TranscribedRegion { final Segment region; final String text; }
class Transcript { final List<TranscribedRegion> regions; String get text; List<String> get tokens; }
abstract interface class SpeechTranscriber {
  Future<bool> isAvailable(); Future<void> load(); // throws ChatModelException
  TranscriptionSession startSession();
  Future<Transcript> transcribeClip(AudioClip clip, List<Segment> regions);
  Future<void> unload(); Future<void> dispose();
}
abstract interface class TranscriptionSession {
  void add(LiveAudioBlock block); Stream<String> get partialText;
  Future<Transcript> finish(); void cancel();
}
// lib/engine/chat/llm/conversation_model.dart
enum ChatRole { partner, user }
class ChatTurn { final ChatRole role; final String text; }
enum Persona { boardMember, hiringManager, curiousColleague }
class ConversationContext { final String topicTitle; final String? topicBrief; final Persona persona; final List<ChatTurn> history; }
abstract interface class ConversationModel {
  String get id; Future<bool> isAvailable(); Future<void> load();
  Stream<String> reply(ConversationContext ctx); // token deltas
  Future<void> unload(); Future<void> dispose();
}
```

`region_segmenter.dart` (pure): speech if probability ≥ 0.5; open after 250 ms speech; close after 400 ms non-speech; pad 150 ms; force-split at 20 s at the lowest-probability chunk in the last 2 s. `List<Segment> feed(LiveAudioBlock)`, `List<Segment> flush()`.

LLM settings: temperature 0.7, top_p 0.8, top_k 20, repeat penalty 1.05, max 96 tokens, context 4096; history = last 8 turns, user turns cut to last 120 words. System prompt: "You are {persona}, in a spoken conversation with an engineer practising executive communication. Topic: {topic}. Speak British English. Reply in at most 3 short sentences. React briefly, then ask exactly one question that probes for their main point, a concrete example, trade-offs, risks, numbers or a recommendation. Never give feedback on their speaking. No lists, markdown, emojis or headings." (`/no_think` for Qwen3.)
`reply_cleaner.dart`: strip `<think>` blocks, markdown markers, emoji, bracketed stage directions; keep ≤ 3 sentences; no `?` → append next scripted probe; empty → scripted reply.

## Analysis rules (exact)

Models (freezed + JSON):
- `TurnMetrics{words, speakingMs, spanMs, openingLatencyMs, pauses: List<int>, vocalFillers, lexicalFillers, hedges, repetitions, regionWordCounts, pointFirst: bool?, usedExample: bool}`
- `SessionMetrics{turns, words, speakingMs, wpm, pausesPerMin, longPausesPerMin, fillersPer100, hedgesPer100, repetitionsPer100, meanAnswerSec, maxRegionWords, leadWithPointRate, exampleRate, mattr, intensifiersPer100, talkShare}`
- `FluencyFlags{syllables, soundRepetitionsPer100Syll?, acousticFillers?, shown: bool}`
- `List<Priority> priorities(SessionMetrics)`

Constants (`lexicons.dart`, `bands.dart`):
- Tokens: lower-case, `’` → `'`, regex `[a-z0-9']+`.
- Vocal fillers: um, umm, uh, uhh, er, erm, ah, hmm, mm.
- Lexical fillers: "basically", "literally", "actually", "you know", "i mean". ("like" is not counted.)
- Hedges: "i think", "i guess", "i suppose", "i feel like", "maybe", "perhaps", "probably", "possibly", "sort of", "kind of", "a bit", "a little bit", "just", "hopefully", "i'm not sure", "i don't know", "might", "could be", "somewhat", "fairly", "i would say".
- Phrase matching: longest first, non-overlapping.
- Repetition: `tokens[i..i+k-1] == tokens[i+k..i+2k-1]` for k = 1,2,3; skip k=1 for "had", "that".
- Point-first: first 30 tokens contain one of "i recommend", "my recommendation", "i'd recommend", "we should", "you should", "the answer is", "in short", "the short answer", "bottom line", "my view is", "the key", "the main", "the most important", "i believe", "my take", or first token is yes/no; AND first 8 tokens contain none of "that's a good question", "that's a great question", "good question", "it depends", "so basically", "to be honest", "let me think"; AND the first token is not "well" ("well" later in the opening, as in "it works well", does not count).
- Example markers: "for example", "for instance", "when i", "last year", "at my", "in my last".
- Intensifiers: very, really, quite, pretty.
- MATTR window 50 (plain type-token ratio under 50 words).
- Pauses: gaps ≥ 400 ms between `speechRegions` within a turn; long ≥ 1500 ms.
- wpm = words ÷ sum over turns of (last region end − first region start).
- Run-on: a recognition region of more than 40 words.

| Metric | good | ok | work on it |
| --- | --- | --- | --- |
| wpm | 130–165 | 110–129 or 166–185 | <110 or >185 |
| Fillers /100 words | ≤2 | 2–5 | >5 |
| Hedges /100 words | ≤2 | 2–4 | >4 |
| Repetitions /100 words | ≤1 | 1–3 | >3 |
| Long pauses /min | ≤2 | 2–4 | >4 |
| Mean answer length | 20–120 s | 10–20 s | <10 or >120 s |
| Lead with the point | ≥0.6 | 0.3–0.6 | <0.3 |
| Intensifiers /100 words | ≤2 | 2–4 | >4 |

Bands are heuristics and the UI says so. Top 3 priorities: all "work on it" first, then "ok", each group ordered: fillers, lead with the point, hedges, pace, long pauses, answer length, repetitions, intensifiers. Each maps to a tip id in `tips.v1.json`.

## Content (`assets/content/chat/`)

- `topics.v1.json`: `{version:1, categories:[{id:'software'|'ai'|'stem', title}], topics:[{id, category, title, opener, brief, followUps:[4..6]}]}`; at least 15 original topics per category.
- Generic probes (Dart const): "What's the one-sentence version of that?", "What would you recommend, and why?", "What's the biggest risk?", "Can you give me a concrete example?", "How would you explain that to a non-technical board member?", "What would you do in the first 90 days?"
- `resources.v1.json`: `{id, title, kind:'organisation'|'technique', url?, description, tags, region}`. Only these URLs:
  - https://www.nhs.uk/conditions/stammering/
  - https://stamma.org/get-help
  - https://stamma.org/get-help/get-help-now-or-chat-us/helpline-webchat-email
  - https://stamma.org/get-help/people-who-stammer/therapy-courses-self-help
  - https://www.rcslt.org/speech-and-language-therapy/
  - https://asltip.com/find-a-speech-therapist/
  - https://www.nhs.uk/conditions/dysarthria/
  - https://www.toastmasters.org/find-a-club
- Technique cards (no URL): PREP, answer first (pyramid), pause instead of "um", one breath per idea, replace hedges with a stated confidence, count your fillers on a replay.
- `tips.v1.json`: `{id, metric, title, how, drill, resourceIds}`.
- Links open only on tap (`url_launcher`, external application).

## Data

Separate drift database `lib/data/chat/chat_database.dart` (`chat.sqlite` in app support, schemaVersion 1, same migration scaffold as `ProgressDatabase`, foreign keys on):
- `ChatSessions` (`ChatSessionRow`): id, startedAt, endedAt (DateTimeCodec), topicId?, topicTitle, persona, mode ('llm'|'scripted'), llmModelId?, asrModelId, metricsJson, flagsJson?, analysisVersion.
- `ChatTurns` (`ChatTurnRow`, index on sessionId, idx): id, sessionId (cascade), idx, role, body, offsetMs, durationMs, regionsJson?, metricsJson?.

`ChatRepository`: `saveSession(record, turns)→id`, `sessions({limit=50})`, `session(id)`, `turns(id)`, `deleteSession(id)`, `deleteAll()`, `Stream<void> changes`. Implementations `DriftChatRepository`, `InMemoryChatRepository`. Settings in `chat_store.json`: `{autoFinishMs:3000, questions:5, persona:'boardMember', fluencyNotes:true}`.

## Speech patterns (phase 5)

- Greedy phoneme decode of `PhonemePosteriors` with frame spans.
- Sound repetition: same consonant (or consonant + vowel) ≥ 3 times within 1.5 s, each ≤ 300 ms, with only blanks or ə/ɐ between.
- Card shown only if the session has ≥ 300 syllables (vowel count), the rate is ≥ 3 per 100 syllables (unverified screening reference, never presented as diagnostic), and at least 2 of the last 3 qualifying sessions reached it.
- Acoustic filler: VAD region 150–900 ms, recognised text empty or a vocal filler, phonemes all in {ə, ɜː, ʌ, ɐ, æ, ɛ, m, h} (check against `light-vocab.json`).
- Not detectable and not claimed: blocks, prolongations, tension, avoidance, voice disorders, dysarthria, cluttering, sound substitutions (confused with accent).
- Wording: "We noticed some repeated sounds (about N per 100 syllables). This app can't diagnose anything and often mis-hears. If you've noticed this yourself and it bothers you, a speech and language therapist can help." Links: NHS stammering, STAMMA, ASLTIP, RCSLT. Help page: if speech changes suddenly, call 999.

## Tasks

Each task: tests included, `dart format`, `flutter analyze --fatal-infos` and `flutter test` green, one commit.

**Phase 1: foundation (fakes only)**
- T1 Navigation: Chat branch at index 4, Dictionary 5; Settings a top-level route with `licences` nested; gear in Home app bar (`context.push`); `dictionary_screen.dart` `go`→`push`; `chat_routes.dart` (`chatPath='/chat'`, `chatSessionPath='/chat-session'`, `chatSummaryPath(id)`); gate `/chat` like other tabs; placeholder screen; contract-request file. Update router, dictionary harness tests.
- T2 Content: the three JSON files, loader, models, providers, `pubspec.yaml` asset folder, `test/content/chat_content_bundle_test.dart` (schema, unique ids, ≥15 topics per category, 4–6 follow-ups, URLs https and in the list, tip resourceIds exist).
- T3 Data: database, repository, schema dump and creation test, settings. Coverage ≥ 85%.
- T4 Analysis: `tokens`, `lexicons`, `bands`, `metrics`, `metrics_calculator`, `priorities`. Table tests for every rule (overlaps, point-first, repetition exclusions, short MATTR, zero-word turns, deterministic order). Coverage ≥ 95%; 200 turns < 50 ms.
- T5 Chat home on fakes: pure `readiness(...)` function, topic picker, settings sections, history list, fakes for transcriber and model. Widget tests for every home state.

**Phase 0: spike on the phone (before phases 2–3; results in `docs/chat-spike.md`)**
- S0 add `sherpa_onnx` and `llamadart`, build release split-per-abi, `tools/release/app_size.py` ≤ 150 MB, Read scoring unchanged on fixtures, no runtime network path in either package.
- S1 recogniser on 10 recorded answers: WER ≤ 15%, RTF ≤ 0.25, p50 finalise ≤ 1.2 s, note whether um/uh appear.
- S2 each LLM: load ≤ 10 s, first token ≤ 2 s (700-token prompt), ≥ 10 tok/s, peak ≤ 2 GB, 15 min soak ≥ 6 tok/s, ≥ 17/20 replies pass the cleaner.
- S3 turn latency p50 ≤ 3.5 s, p90 ≤ 6 s.
- S4 filler precision ≥ 0.8, recall ≥ 0.6; repetition false alarms ≤ 0.5/100 syllables, ≥ 50% caught. Else phase 5 ships disabled.

**Phase 2: guided mode end to end**
- T6 model store and manifest parsing, `tools/models/chat/` script with tests, extend `tools/ci/check_licences.py`.
- T7 region segmenter, `SherpaSpeechTranscriber` in a worker isolate (2 threads), clip fallback, on-device test with fixtures.
- T8 session controller and screen; each turn's clip is discarded as soon as it is transcribed and measured, and on cancel or error (T14 later extends this to the end of the session); scripted model (opener, follow-ups in order, generic probe after every 2nd, closing line). `fake_async` tests for every phase.
- T9 analysis, save, summary, history.
- T10 delete-all, licences, handoff, README, goldens (on Linux).

**Phase 3:** T11 llama model, prompts, reply cleaner, sentence streaming, per-turn scripted fallback. T12 device gating (<3400 MB guided only; <6000 MB "may be slow"; else recommended).
**Phase 4:** T13 device checklist (audio focus, Bluetooth, calls, backgrounding, long session, Wi-Fi wait, delete mid-session).
**Phase 5:** T14 phoneme events, fillers, fluency patterns; turn clips in `<temp>/chat_clips/`, deleted after analysis, on cancel and at start-up. T15 card, help screen, switch; never claim the user has "stammer/stutter/disorder" or "diagnosis".

**Phase 6 (optional, after the rest works):** a short LLM comment on the content of the answers, labelled "AI opinion, may be wrong", 2 points, 20 s budget, skippable, never about speech patterns.

**Merging:** do not merge `feat/chat` to `main` before Phase 2 is done, or the app ships a tab that cannot hold a conversation.

## Reviewer checklist

- No edits in `lib/core/`.
- Network only in the model store; model sources are local paths.
- Every model has a `docs/licences.md` row, Licences-page entry and licence text; no model files in git.
- arm64 APK ≤ 150 MB; Read scoring unchanged.
- Recorder never starts before `speak` completes; clips deleted on every path; no audio persisted.
- Analysis constants match this document; bands labelled heuristic.
- Speech-pattern card: no diagnostic language, thresholds and multi-session rule, off switch, limits shown, verified URLs only.
- All listed UI states have widget tests. Coverage gates met. Tests updated, not deleted.
- Delete all data clears chat database, store and clips.
