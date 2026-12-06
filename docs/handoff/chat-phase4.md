# Handoff: Chat phase 4 (T13, device checklist)

Branch `feat/chat-phase4-device`, from `main` (Phases 1 and 2). Plan: `docs/chat-plan.md`.
Phases 3 (conversation model, RAM gating) and 5 (speech patterns) are built elsewhere.

**Nothing here has been tried on a phone.** Real calls, Bluetooth and audio focus on the
Pixel 8 Pro (Tensor G3) cannot be tested from the build machine. The logic is covered by
tests on a fake phone; the Kotlin compiles (one release build, see the end). Section
"Owner device checklist" is what to run by hand.

## What was built

### The phone's audio, in two halves

- **Native (thin):** `android/.../AudioSessionBridge.kt`, registered from `MainActivity`.
  Channels `speech_coach/audio_session` (`acquireFocus`, `releaseFocus`, `inCall`,
  `route`) and `speech_coach/audio_session/events`. It only reports: focus lost or
  gained, call started or ended, and the **kind** of output in use (`builtIn`, `wired`,
  `bluetooth`). Events are watched only while a conversation listens.
- **Dart (the decisions):** `lib/engine/chat/device/`
  - `device_events.dart`: `DeviceEvent`, `AudioRoute`, `PauseReason`.
  - `interruption_machine.dart`: pure `InterruptionMachine`, event in, pause reason out.
  - `long_session_guard.dart`: pure `LongSessionGuard` (active time, excluding pauses).
  - `chat_audio_session.dart`: the interface `ChatAudioSession`, the Android channel
    implementation, and `UnsupportedChatAudioSession` (iOS, desktop: reports nothing).
  - Fake: `lib/engine/chat/fakes/fake_chat_audio_session.dart`.
  - Provider: `lib/ui/chat/session/device_providers.dart` (`chatAudioSessionProvider`).

### Behaviour, one line per checklist item

| Item | What happens |
| --- | --- |
| Audio focus | The conversation asks for focus (transient, speech, assistant usage) when it starts or resumes and holds it until it pauses, fails, finishes, is abandoned or disposed (released on every one of those paths). Another app taking it (loss, or transient loss) pauses with "another app is using the sound". Ducking requests (navigation prompts, notifications) are ignored. (`flutter_tts` does not ask for focus unless `speak(focus: true)`, which Chat does not use, so our own voice causes none.) Chat's microphone plug-in no longer handles focus itself on Android (`audioInterruption: none`), because two handlers would pause each other. |
| Bluetooth and headsets | Output kind is watched. External to phone-only pauses ("headphones disconnected", so the voice does not suddenly play out loud). Phone to external, or one external kind to another, pauses ("audio device changed"). Resume takes the route as it is then. A Bluetooth headset adding its call channel when the microphone opens stays "bluetooth" and is not a change. The microphone is routed by the system and the `record` plug-in (it manages Bluetooth SCO itself, as before for Read); this phase does not route it by hand. |
| Phone calls | Call state (`AudioManager.mode`: call, VoIP call, ringing, screening; no permission) is checked when a conversation starts or resumes and **again just before every recording**. A call pauses ("Paused for a call"; call-redirect modes count as calls); a focus loss that came with the call is forgotten, so the card says "The call has ended" afterwards, never "another app". Resume is disabled until the call ends; after it ends the card says so and the user taps Resume. Nothing resumes by itself. Nothing is recorded during a call, including one that started without any event reaching the app. |
| Backgrounding, screen lock | Reviewed: pause on `hidden` and `paused` is right (Android screen lock goes inactive, hidden, paused; the notification shade is inactive only and does not pause). It now also records that the app is hidden, so Resume is disabled while off screen, and a call or focus loss while hidden updates the pause reason. The microphone is closed and the unfinished answer discarded as before. |
| Wake lock | The keep-screen-on flag is now set only while the conversation runs; cleared when paused, on error, when finished/saving, when closed by deletion and when the screen goes. (Before, it stayed on while paused.) |
| Long session | The limit is checked before every question is asked or re-asked (also after a pause and when nothing was recognised), so answers that never recognise cannot go on for ever. After 15 minutes of active time (pauses not counted) the screen shows "You've been talking for a while..." with a Wrap up button (opens the existing End confirmation). After 30 minutes the partner ends at the next question with the closing line and the summary is saved. This also stops a conversation that never recognises anything from asking for ever. |
| Wi-Fi wait and resume | The downloader (A2, unchanged) already waits for Wi-Fi, goes back to waiting if Wi-Fi is lost, resumes from the part file and verifies SHA-256. The card now says: while waiting, "It carries on by itself when you connect to Wi-Fi. Nothing is downloaded over mobile data." plus how much is kept; after a cancel, failure or app restart, "Partly downloaded: X of Y. It carries on where it stopped"; button "Resume download over Wi-Fi" (or "Try again" after a failure). `lib/ui/chat/download_wording.dart`. A download does not carry on if the app is killed: the user taps Resume. |
| Delete data mid-session | `ChatSessionRegistry` (`session/session_registry.dart`): every open conversation screen registers a stop function. Settings "Delete all data" calls `stopAll()` before it touches Chat data. The conversation is abandoned (microphone closed, clip discarded), a save in progress is waited for (so the deletion removes it), nothing is saved afterwards, and the screen shows "Conversation closed: Your data was deleted..." with Back. |
| iOS microphone text | `ios/Runner/Info.plist` now reads: "The microphone records you reading aloud so the app can score your pronunciation, and your spoken answers in Chat conversations. Recordings stay on your phone and are never uploaded. Chat audio is turned into text on your phone and is not kept." Same text in `store/appstore/privacy-label.md` (one line, R1's folder). |
| Leave, then start at once | Each conversation now waits for the previous one's microphone cleanup (a per-recorder gate in the controller) before opening it, so an old conversation still opening the microphone no longer makes the new one stop with "Something went wrong". Test: `chat_session_device_test.dart`. A recorder that is genuinely busy for another reason still ends in the error (the existing test is unchanged). |

### Pause cards (words, in `session/pause_card.dart`)

Each has an icon (hidden from screen readers), a title and explanation read out together
as one live region when it appears, and a Resume button (disabled during a call).

| Reason | Title |
| --- | --- |
| App left the screen | Paused |
| Another app's sound | Paused: another app is using the sound |
| Call, on | Paused for a call |
| Call, over | The call has ended |
| Headset gone | Paused: headphones disconnected |
| Device changed | Paused: audio device changed |

### Android manifest and permissions

**No change, nothing added.** Audio focus, `AudioManager.mode` and the output device
list need no permission. Deliberately not requested: `READ_PHONE_STATE` (call state comes
from the audio mode instead), `BLUETOOTH_CONNECT` (only the kind of output is read, not
device names), `FOREGROUND_SERVICE*` (the microphone is closed whenever the app is not
visible), `WAKE_LOCK` (the window flag is used). `INTERNET` and `ACCESS_NETWORK_STATE`
remain only for the one-time, user-started model downloads. No new runtime network
behaviour, no new package, so `docs/licences.md` is unchanged.

## How to use

- `ChatSessionController(audio: ref.read(chatAudioSessionProvider), ...)`; the screen
  forwards the app lifecycle with `controller.handle(DeviceEvent.appHidden / appShown)`.
  Without `audio` (tests, iOS) only the lifecycle pauses.
- `controller.pause([PauseReason])`, `controller.resume()` (no-op while `!canResume`),
  `ChatSessionState.pauseReason`, `ChatSessionState.wrapUp`.
- Anything that deletes Chat data must `await ref.read(chatSessionRegistryProvider).stopAll()` first.

## Tests

- `test/engine/chat/device/`: the machine (every rule), the guard, event parsing, the
  channel implementation on mock channels, the fake.
- `test/ui/chat/session/chat_session_device_test.dart` (`fake_async`): focus held and
  released on every path, focus loss, regained focus does not resume, resume refused by
  another app, call pauses and blocks Resume, call at start, call with no event, headset
  removed and added, hidden and shown, long session (15 and 30 minutes, paused time not
  counted), the microphone race (fails without the fix).
- `test/ui/chat/chat_session_screen_test.dart`: pause cards, disabled Resume, screen
  reader live region, wake lock calls, wrap-up banner, deletion mid-session (stops,
  discards, saves nothing, waits for a save).
- `test/ui/chat/download_wording_test.dart` and `chat_screen_test.dart`: Wi-Fi wait and partial download.
- `test/ui/settings/settings_screen_test.dart`: conversations stop before deletion.

## Owner device checklist (Pixel 8 Pro, release build)

Start a Chat conversation (guided mode is enough) each time. "Pass" means the pause card
appears, the microphone indicator in the status bar goes off, and Resume asks the same
question again.

1. **Music.** Play music (any app), start Chat: the music pauses while Chat talks. Start
   music from another app mid-answer: Chat pauses ("another app is using the sound").
   Stop the music, tap Resume: Chat continues.
2. **Notification and navigation sounds.** Receive a message with sound or a navigation
   prompt while Chat speaks: Chat must **not** pause (ducking only).
3. **Incoming call, answered.** Ring the phone while listening: pause card "Paused for a
   call", status-bar microphone indicator off. Answer, talk, hang up. The card then says
   "The call has ended"; nothing resumed by itself; tap Resume.
4. **Incoming call, declined**, and a **WhatsApp or video call**: same pause. Resume
   disabled while ringing or on the call.
5. **Start Chat during a call.** Chat should open and immediately show "Paused for a call"
   with no voice and no recording.
6. **Wired or USB headset** (if you have one): plug in mid-conversation, expect "audio
   device changed"; unplug, expect "headphones disconnected" and the voice does not blast
   from the speaker before you tap Resume.
7. **Bluetooth earbuds.** Connect before starting: the voice comes out of them and your
   answers are recognised (this relies on the system's Bluetooth microphone routing; it
   may sound worse because of the call-quality Bluetooth profile). Switch them off
   mid-answer: pause "headphones disconnected". Switch them on mid-conversation: pause
   "audio device changed". The recognition quality over Bluetooth is not guaranteed.
8. **Home button and screen lock**, mid-answer and while the partner speaks: pause on
   return, answer discarded, question asked again. The microphone indicator goes off as
   soon as the app is hidden. The screen should time out normally while paused.
9. **Notification shade pulled down** (not a pause) and **split-screen** (record what
   happens; not designed for).
10. **Screen stays on** during a long answer (about 2 minutes) and goes back to normal
    after leaving Chat.
11. **Long session.** Easiest: set questions to 8 and take about 15 minutes with long
    answers: the "Wrap up" prompt appears. It finishes by itself after 30 minutes of
    conversation (waiting in a pause does not count).
12. **Leave then start at once.** Start a conversation, press Back and Leave the moment
    the card says Listening or Getting ready, then Start again immediately, five times.
    None may show "Something went wrong".
13. **Download.** Start the speech model download on Wi-Fi, turn Wi-Fi off: card says
    waiting, it keeps what it has and says nothing is fetched over mobile data. Turn
    Wi-Fi on: it carries on by itself. Cancel half-way, leave the app, come back:
    "Partly downloaded", "Resume download over Wi-Fi". Kill the app mid-download and
    reopen: same.
14. **Delete all data while a conversation is open** (only reachable through multi-window
    or a second task; if you cannot reach it, skip): the conversation shows "Conversation
    closed", nothing appears in history afterwards.
15. **Back out of the app from Home without using Chat** (never open the Chat tab): no
    crash, no "app stopped" dialog (the audio bridge is torn down in `onDestroy`).
16. Watch the status-bar microphone indicator in every case above: it must never stay on
    when the app is paused or left.

## Known gaps

- **iOS has no call, focus or route events.** Only the app lifecycle pauses, and the
  `record` plug-in's own interruption pause stays on there (iOS keeps
  `audioInterruption: pause`). A Swift bridge was not written: it could not be built
  or checked here (no Xcode), and the Runner project file would need editing. A phone
  call on iOS moves the app to inactive only; whether that is enough is untested.
- **Android below 12** has no mode-change listener: calls are noticed through the focus
  loss a call causes, through route events and by the check before every recording.
- A focus loss is treated as a pause even if it is a very short sound that asks for
  exclusive focus; if that proves annoying on the device, only `AUDIOFOCUS_LOSS` and
  `LOSS_TRANSIENT` reach Dart today and the decision is one line in
  `interruption_machine.dart`.
- The two limits (15 and 30 minutes) are constants in `LongSessionGuard`; there is no setting.
- A paused conversation holds the loaded speech model (and, in Phase 3, the conversation
  model) until the user leaves; nothing times it out.
- Device naming is not shown ("Bluetooth headset"): that would need `BLUETOOTH_CONNECT`.
- Delete all waits at most 10 seconds for each open conversation to stop, then goes on.
- A resumed download may still refetch a file when the server ignores Range requests or a checksum fails; the card does not promise otherwise.
- A wipe cannot stop a conversation in a different process or one that has already left
  the screen but is still saving; saves are awaited only for open screens.

## Test results and the build (corrected)

- Full `flutter test --coverage` on Windows: **22 failures**, none in code this phase
  changed: 14 CI-variant goldens, 4 timing benchmarks, 2 `sherpa_host_test.dart`
  timeouts under load, `test/e2e/fixture_clips_test.dart`, and
  `test/ui/settings/licences_screen_test.dart`.
- `BRITFONE_LICENSE.txt` is **not** missing. `licences_screen_test` fails because
  `core.autocrlf` gives `pubspec.yaml` CRLF line endings on Windows and the test
  searches for `- assets/content/
`.
- The one release build (55.1 MB) only proved the Kotlin compiles. The worktree lacks the
  git-ignored `assets/models/light-model.onnx` and `light-vocab.json`, so that APK is
  **not valid for the size gate, for Read scoring or for the device checklist**. The
  owner must build from a checkout that contains `assets/models/light-model.onnx`.

## Goldens

No golden was generated. None change (the pause card, banner and model card text have no
golden). Goldens that already needed regenerating on Linux are listed in `docs/handoff/chat.md`.

## Files edited outside new files

`android/.../MainActivity.kt`, `lib/engine/audio/mic.dart` (optional interruption mode),
`lib/engine/chat/chat_recorder.dart`, `lib/ui/chat/chat_ui_providers.dart`,
`lib/ui/chat/chat_session_screen.dart`, `lib/ui/chat/session/chat_session_controller.dart`,
`lib/ui/chat/chat_model_card.dart`, `lib/ui/chat/README.md`,
`lib/ui/settings/settings_screen.dart` (one call), `ios/Runner/Info.plist`,
`store/appstore/privacy-label.md`, and their tests.
