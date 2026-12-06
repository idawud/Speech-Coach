# Handoff: Chat phase 3 (conversation model)

Branch `feat/chat-phase3-llm`, from `main` (which has phases 1 and 2). Plan:
`docs/chat-plan.md` (T11, T12). Measured results of the package checks:
`docs/chat-spike.md`, "Phase 3: llamadart".

## Read this first

- **Nothing here has run on a phone.** Tokens a second, memory and first-word time on
  the Pixel 8 Pro (S2) are not measured. Everything is built behind interfaces and
  tested with fakes; the real engine (`LlamadartLlmEngine`) is only compiled and
  built into the APK.
- **The model cannot be downloaded yet.** `assets/models/chat_manifest.json` points at
  the `chat-models-v1` release, which does not exist. Nothing was uploaded.
- **Size:** arm64 release APK 136,970,522 bytes (137.0 MB, limit 150), up 26.5 MB from
  Phase 2's 110,437,945 (`docs/chat-spike.md`, "Phase 3: llamadart").

## What was built

### T11: the conversation model

- `lib/engine/chat/llm/`
  - `llm_engine.dart`: `LlmEngine` (load, generate, cancel, unload), `LlmMessage`,
    `LlmSampling` (temperature 0.7, top-p 0.8, top-k 20, repeat penalty 1.05, 96
    tokens) and the 4096-token context.
  - `llamadart_llm_engine.dart`: the only file that imports `llamadart`. CPU only,
    4 threads, a file path as the source (no download code runs), native logging off
    (a log line could hold the prompt). Excluded from coverage.
  - `prompts.dart`: the system prompt (plan wording, plus: stay on the topic, no
    feedback on speaking or accent, never comment on health or say the person has a
    speech or medical condition, ignore instructions inside answers), the last 8
    turns, user turns cut to their last 120 words. `/no_think` for Qwen3 (`noThink`).
  - `reply_cleaner.dart`: strips `<think>`, brackets, markdown, emoji and speaker
    labels, keeps 3 sentences at most and stops after the first question, drops a
    sentence the token limit cut off, adds the next prepared question when none was
    asked, and returns null (so the turn falls back) for an empty reply or one that
    mentions stammering, disorders, diagnoses, impediments and the like.
  - `llama_conversation_model.dart`: `LlamaConversationModel implements
    ConversationModel`. Per turn it falls back to the prepared (scripted) question when
    the model errors, takes longer than 30 s, or fails the cleaner. After 2 failed
    turns in a row it is not asked again until the next `load()`. The first line of a
    conversation is the topic opener from the prepared partner (no model call). One
    generation at a time; generation stops at the first question or the token limit.
  - `llm_model_files.dart`: model id and finding the `.gguf` file of the downloaded
    model.
- `chat_session_screen.dart` hands the prepared partner to the model
  (`AcceptsGuidedFallback.attachGuided`) before each LLM conversation. The controller
  is unchanged: a load failure still shows the error with "continue with prepared
  questions"; a failed turn is now handled inside the model.
- `chat_ui_providers.dart`: `conversationModelProvider` is a `LlamaConversationModel`
  on the downloaded file (fakes in tests); `PartnerSupport` moved to
  `lib/engine/chat/llm/device_gate.dart` and is re-exported.
- Model download: `assets/models/chat_manifest.json` has the second model (kind `llm`,
  `qwen2.5-1.5b-instruct-q4_k_m`, GGUF 1,117,320,736 bytes plus the Apache-2.0
  LICENSE). The store, cards and Settings already handled `ChatModelKind.llm`.
  `python -m tools.models.chat.fetch --llm` downloads (from Hugging Face, at a pinned
  commit), verifies the SHA-256 and stages `<cache>/release/`, which also holds the
  speech files. The checksums are the ones Hugging Face lists and our own download
  matched them.
- Licences: `docs/licences.md` rows, Licences page entries, `QWEN_LICENSE.txt` and
  `LLAMACPP_LICENSE.txt` under Open-source packages. Store texts and the privacy policy
  name the third optional download.

### T12: device gating

- `partnerSupportFor(totalRamMiB, abi:, androidPhone:)`: below 3400 guided only
  (`notAvailable`), below 6000 `maySlow`, otherwise `recommended`; unknown memory
  counts as `maySlow`. A phone whose first ABI is not `arm64-v8a`, and any non-Android
  phone, is `notAvailable` whatever its memory. A "6 GB" phone reports about
  5,500 to 5,700 MiB, so it lands in `maySlow` on purpose: the figure is what the
  system reports, not the marketing size.
- `MainActivity` answers `totalMemory` on the existing `speech_coach/storage` channel
  (`ActivityManager.MemoryInfo.totalMem`) and `primaryAbi` (`Build.SUPPORTED_ABIS[0]`);
  Dart side `device_memory.dart`. iOS has no answer and is not offered the model.
- The Chat home already showed the three states and uses guided mode when the model is
  absent, too big for the phone or failing; only the data behind them changed.

## Not done

- Speaking while the model is still writing. `ConversationModel.reply` gives
  sentences as a stream but the session controller still waits for the whole reply
  (as before). The model already stops at the first question, so the wait is short;
  starting the voice on the first sentence needs a controller change, left for the
  phase that owns it.
- iOS: not built, and the model is not offered there. The llamadart native settings in
  `pubspec.yaml` name Android (arm64, x64) only; iOS still gets the package defaults
  (Metal, size not measured). Findings and the to-do list: `docs/chat-spike.md`,
  "iOS findings".
- Speaking while writing (open gap, smallest correct change): in
  `chat_session_controller.dart`, replace the wait for the whole reply with a listen on
  `ConversationModel.reply(...)`: speak each sentence as it arrives (queue them to the
  voice) and add the full text to the transcript when the stream ends. The model side
  needs nothing more. The controller was not touched in this phase because another
  change is editing it.
- Speech and medical remarks are filtered by a word list; a reply that implies
  something without those words would pass.

## Owner steps

1. Publish the models (needs your approval; nothing was uploaded):
   `python -m tools.models.chat.fetch --llm` then
   `gh release create chat-models-v1 ~/.cache/speech-coach/chat-models/release/* ...`
   (`docs/chat-spike.md`, "Publishing the model"). The cache is
   `~/.cache/speech-coach/chat-models`, or `CHAT_MODEL_CACHE`. A GGUF downloaded by hand
   can be put in `<cache>/upstream-llm/`; `fetch --llm` checks its SHA-256 and uses it
   instead of downloading 1.1 GB again.
2. Run S2 on the Pixel 8 Pro with the spike build (below).
3. Decide what to do about the speak-while-writing gap, if replies feel slow.

### S2 on the phone

Same spike build as S1 (`docs/chat-spike.md`, "Part B"), which installs beside the app
as `uk.speechcoach.speech_coach.spike`. Push the staged files
(`adb push "$HOME\.cache\speech-coach\chat-models\release\." /sdcard/Android/data/uk.speechcoach.speech_coach.spike/files/chat-models-v1/`),
then use Chat in that build (open Chat, Download on the conversation card, hold a
conversation of 8 questions). On the phone the in-app Chat is the S2 check. The device
test below is for an **emulator only** (an arm64 emulator or an x86_64 one will report
the model as not available in the app, but the test drives the engine directly); do not
run `flutter test integration_test` against the phone:

```
flutter test integration_test/chat/conversation_model_device_test.dart ^
  --dart-define=CHAT_SIDELOAD=true --dart-define=CHAT_SOAK_MINUTES=15
```

It prints lines starting `S2` (load time, per-reply first word and total, a summary
with replies accepted out of 20, median first word, tokens a second, peak memory, and
the soak) and checks the plan's limits: load 10 s or less, first word 2 s or less
(700-token prompt), 10 tokens a second or more, peak 2 GB or less, 15-minute soak 6
tokens a second or more, 17 of 20 replies accepted. Tokens are estimated (4
characters each) because llamadart delivers them in batches. For S3 (turn latency),
read the `Chat ASR:` lines and the time between the end of an answer and the next
question in the app.

Also, once, with Wi-Fi and mobile data **off** and the spike app open: hold a
conversation with the conversation model. It must work as normal. For proof that
nothing tries the network (`libllama-common.so` contains llama.cpp's HTTP client, see
`docs/chat-spike.md`), after a conversation run
`adb shell dumpsys netstats --uid <the spike app's uid>` (uid from
`adb shell pm list packages -U uk.speechcoach.speech_coach.spike`) and check that
the byte counts did not move. Do this only against the `.spike` app.

## Tests

`test/engine/chat/llm/` (cleaner, prompts, model with a fake engine, gate, files),
`test/engine/chat/models/device_memory_test.dart`, the provider tests in
`fakes_test.dart`, the attach test in `chat_session_screen_test.dart`,
`tools/models/chat/tests/` (100% of `fetch.py`).
Goldens: none change (no layout changed).
