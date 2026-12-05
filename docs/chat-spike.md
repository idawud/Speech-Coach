# Chat spike (docs/chat-plan.md, Phase 0)

Measured results only. Anything not measured says so.

## S0: packages in the app (2026-12-05)

**Verdict: pass for `sherpa_onnx` on Android (build and host evidence). `llamadart`
dropped for now (Phase 3). Not yet run on a phone; iOS not built.**

Built on Windows 11 with Flutter 3.47.7: `flutter build apk --release --split-per-abi`,
then `python -m tools.release.app_size` on the arm64 APK.

| arm64-v8a release APK | Bytes | App size tool |
| --- | --- | --- |
| Before (given baseline) | 101,666,716 | 101.7 MB |
| With `sherpa_onnx` 2.0.3 (kept) | 110,107,933 | 110.1 MB, OK |
| Plus `llamadart` 0.25.1, default settings | 205,822,086 | 205.8 MB, **too large** |
| Plus `llamadart` 0.25.1, llama.cpp CPU only | 134,603,728 | 134.6 MB, OK (not kept) |

With sherpa only, the armeabi-v7a APK is 99,247,007 bytes and x86_64 115,525,296.

### Versions and licences

- `sherpa_onnx` 2.0.3 and its platform packages: Apache-2.0 (LICENSE file in each).
  Pinned exactly in `pubspec.yaml`. Its changelog for 2.0.0 says "Remove espeak-ng and
  piper-phonemize from sherpa-onnx (#4055)"; the shipped Android libraries contain no
  `espeak_*` symbols. This matters: older versions linked eSpeak NG (GPL), which
  `docs/licences.md` notes under the Piper voices.
- `llamadart` 0.25.1: MIT. Published 2026-12-04, one day before this check.
- The sherpa Android plug-in uses `compileSdk` 34: Gradle installed SDK platform 34 on
  the first build.

### ONNX Runtime: one library, not two

The first build failed:

```
2 files found with path 'lib/arm64-v8a/libonnxruntime.so' from inputs:
  ...sherpa_onnx_android_arm64...  and  ...onnxruntime-android-1.23.2...
```

- sherpa ships ONNX Runtime **1.28.2**; `libsherpa-onnx-c-api.so` is linked to the
  versioned symbols `VERS_1.28.2`, so Microsoft's 1.23.2 cannot serve it. There is no
  `onnxruntime-android:1.28.2` on Maven Central to align both.
- The app (`ctc_session.dart`, `silero_vad.dart`) opens `libonnxruntime.so` by name and
  uses the C API (version 14), which newer versions keep. `onnxruntime_v2` has no Java
  or native code of its own on Android.
- Fix: `android/app/build.gradle.kts` excludes
  `com.microsoft.onnxruntime:onnxruntime-android`. This is explicit, not a `pickFirst`
  whose winner depends on the build. The APK has exactly one `libonnxruntime.so`
  (1.28.2). The now unused R8 keep rules for ONNX Runtime's Java classes were removed.
- sherpa's build keeps the NNAPI provider but **not XNNPACK** (the APK's
  `libonnxruntime.so` has no XNNPACK kernels), unlike Microsoft's package it replaces.
  A build with `--dart-define=ORT_ACCELERATOR=xnnpack` will therefore fall back to the
  CPU. The default build asks for no accelerator, so it is not affected.
- Its libraries are aligned for 16 KB pages.

**Consequence: Read scoring and the voice detector now run on ONNX Runtime 1.28.2 on
Android, not 1.23.2.**

Checked on the Windows x64 host (not on arm64): the bundled light model, the scorer and
Silero VAD on the four clips in `test/e2e/fixtures/`, with ONNX Runtime 1.23.2 (the
`onnxruntime` Python wheel's DLL) and 1.28.2 (sherpa's Windows DLL).

| | Result |
| --- | --- |
| Overall, accuracy and fluency scores | identical on all four clips |
| Word statuses (good / close / fix / missed) | identical |
| Individual word scores | 7 words differ, by 1 point (one by 3, in the off-script clip) |
| Best phoneme per frame | 1 difference in 767 frames (off-script clip) |
| Phoneme log-probabilities (cells above e^-8) | mean difference about 0.05, largest 0.46 |
| Voice detector probabilities | identical |

So scoring is the same in practice, not bit for bit. The I2 calibration and the
accuracy figures in `docs/eval-report.md` were measured on the older runtime and have
not been re-run. The 1.22.0 DLL the `onnxruntime_v2` plug-in ships for Windows gave
output identical to 1.23.2.

(How: a temporary host test opened the models through `OrtCtcModelSession` and
`SileroVadBackend` with each DLL's path. `ctc_session.dart` passes a UTF-8 model path,
which ONNX Runtime on Windows does not accept, so it was patched for the measurement
only and restored.)

Not built: iOS. There the app uses the `onnxruntime-objc` 1.23.0 pod, and sherpa brings
a dynamic framework with its own runtime inside, so a file clash is not expected. This
is unverified and needs a Mac.

### Network paths

`sherpa_onnx`:

- Dart code: no `HttpClient`, socket or URL use.
- Android libraries: `libsherpa-onnx-c-api.so`, `libsherpa-onnx-cxx-api.so` and
  `libonnxruntime.so` import no socket or name-lookup functions (their dynamic symbol
  tables were read from the APK).
- The merged release manifest has no new permission.

`llamadart` (relevant to Phase 3):

- Its build hook downloads native libraries from GitHub releases at build time.
- Its Dart code has a download manager (`HttpClient`) for `http(s)` and Hugging Face
  model sources, and a web loader that uses a CDN. A local file path does not use them.
- `libllama-common.so` and `libLiteRtLm.so` import socket functions
  (`socket`, `connect`, `getaddrinfo`).

### Why `llamadart` was dropped

With default settings it adds LiteRT-LM (32 MB + 5 MB), a Vulkan backend (28 MB) and
`libwebgpu_dawn.so` (6 MB) besides llama.cpp: 205.8 MB, over the 150 MB limit. It is
only needed for the conversation model (Phase 3), so it is not a dependency now.

For Phase 3: this `pubspec.yaml` block built an arm64 APK of 134.6 MB (llama.cpp on the
CPU only), leaving about 15 MB:

```yaml
hooks:
  user_defines:
    llamadart:
      llamadart_native_runtimes: [llama_cpp]
      llamadart_native_backends:
        platforms:
          android-arm64: [cpu]
```

Before adopting it, Phase 3 needs to decide about the socket imports above and recheck
the ONNX Runtime and size results.

### Still to check on a phone

- The app starts, Read scores a passage and the voice detector works with the single
  ONNX Runtime 1.28.2.
- Speech recognition loads (S1 below).

## Speech recognition on the development computer (not S1)

`test/engine/chat/asr/sherpa_host_test.dart` runs the app's pipeline (voice detector,
region segmenter, live session, worker isolate, real Moonshine base-en int8) on the
repository's WAV fixtures. Windows 11 x64, 2026-12-05. It is skipped where the model
is not cached (so also in CI).

| Clip (voice) | Said | Live path heard | Word errors |
| --- | --- | --- | --- |
| `l1-003.wav` (Kokoro) | I think I left my keys in the kitchen. | the same | 0 of 9 |
| `l1-004.wav` (Kokoro) | My dad has a bad back, so he can't run. | the same | 0 of 10 |
| `l1-014.wav` (Kokoro) | Did you remember to bring your lunch box from the van? | the same | 0 of 11 |
| `clean_read.wav` (eSpeak) | On Thursday we walked by the river. | On Thursday we walked Tyler River. | 2 of 7 |

The whole-clip path (no segmenting) got all four right. The one error depends on where
the region starts: with the region beginning 138 or 150 ms into the file the model
says "Tyler River", at 0 or 100 ms it is right. This is one robotic voice and nothing
was tuned for it; if S1 shows lost or wrong words at the edges of regions, look at the
150 ms padding first.

On this computer the model loaded in 1.6 to 1.9 s and recognition took about 0.05 to
0.11 of the audio's length. This says nothing about the phone. All the audio is
synthetic and contains no "um" or "uh".

## S1: recogniser on the owner's answers (not run)

Asks for: WER 15% or less, real-time factor 0.25 or less, p50 finalise 1.2 s or less,
and a note on whether "um" and "uh" appear. **None of this is measured yet.**

Needs once: `python -m tools.models.chat.fetch` (already done on this computer; the
cache is `~/.cache/speech-coach/chat-models`) and `ffmpeg` on the PATH.

### Part A: word errors and um/uh (computer only, no phone changes)

1. Record 10 answers of 30 to 90 s each with any recorder app on the phone, speaking
   freely as in a conversation. Hold the phone as you would in the app (20 to 30 cm).
2. Copy them to a folder **outside the repository**, e.g. `C:\chat-s1\a01.m4a` to
   `a10.m4a` (wav, m4a, mp3, ogg, opus, flac, aac, mp4 and 3gp are read).
3. Next to each, write `a01.txt` with exactly what you said, including every "um",
   "uh" and repeated word. Write numbers as words.
   (Quicker, but it flatters the result: create empty `.txt` files, run step 4, paste
   each "heard" line into its file and correct it while listening. "um" and "uh" that
   the recogniser dropped must be added back by ear.)
4. In Git Bash, from the repository:

```bash
export PATH="$HOME/flutter/bin:$PATH"
CHAT_S1_DIR=C:/chat-s1 flutter test test/engine/chat/asr/spike_s1_test.dart
```

It prints WER (with and without um/uh), how many um/uh were found, and the computer's
real-time factor, and writes the same to `C:\chat-s1\report.txt`. These recordings
and the report stay on your computer; do not commit them.

Part A feeds the files through the app's own segmenter and recogniser, but not through
the app's microphone settings (the recorder app may apply noise suppression).

### Part B: speed on the phone

The spike build installs **beside** your copy of the app, as a separate app with the
id `uk.speechcoach.speech_coach.spike`, so it cannot touch your app or its data. Both
show the same name and icon: remove the spike one afterwards. Do not run
`flutter test integration_test` or `flutter run` against the phone.

In PowerShell, from the repository, phone connected, with no other `flutter` command
running (a test run rewrites the plug-in registrant under the build, which then fails
on `integration_test`):

```powershell
$env:Path = "$HOME\flutter\bin;$env:LOCALAPPDATA\Android\Sdk\platform-tools;$env:Path"
flutter build apk --release --split-per-abi --target-platform android-arm64 --dart-define=CHAT_SIDELOAD=true --android-project-arg=chatSpike=true
& (Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools\*\aapt2.exe" | Select-Object -Last 1) dump packagename build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
# The line above MUST print uk.speechcoach.speech_coach.spike. If it does not, stop.
adb install build\app\outputs\flutter-apk\app-arm64-v8a-release.apk
```

Open the new app, finish onboarding and **open the Chat tab before pushing**: this
build then creates the folder the files go into. Do not create it with `adb shell
mkdir`: it would belong to the shell user and the app might not be able to read it.
Then copy the model files (about 287 MB) and watch the log:

```powershell
adb push "$HOME\.cache\speech-coach\chat-models\release\." /sdcard/Android/data/uk.speechcoach.speech_coach.spike/files/chat-models-v1/
adb logcat -c
```

In the app, open Chat and tap Download on the speech model card. In this build that
copies the pushed files and checks their SHA-256 sums; nothing is downloaded. (That
the app can read files pushed this way has not been tried. If the card says the file
is not on the server, it could not see them.) Then hold at least one conversation of 8
questions, ending most answers with "I've finished" straight after your last word (an
answer ended by silence has already been recognised, so it measures nothing). Then:

```powershell
adb logcat -d -s flutter | Out-File -Encoding utf8 chat-asr.log
python -c "import re,statistics as s; t=open('chat-asr.log',encoding='utf-8-sig').read(); f=[int(x) for x in re.findall(r'turn finished in (\d+) ms',t)]; r=[int(m)/1000/float(a) for a,m in re.findall(r'([\d.]+) s recognised in (\d+) ms',t) if float(a)>0]; print('turns',len(f),'p50 finalise ms',s.median(f),'| regions',len(r),'median real-time factor',round(s.median(r),3))"
Remove-Item chat-asr.log
```

Also note the "model loaded in" line, and whether Read still scores a passage normally
in the spike app (S0's remaining phone check). Remove the spike app with
`adb uninstall uk.speechcoach.speech_coach.spike` (check the `.spike` ending: without
it you would remove your real app and its data).

## S2, S3, S4

Not run: they need the conversation model (Phase 3) and phoneme events (Phase 5).

## Publishing the model (owner's approval needed)

`assets/models/chat_manifest.json` points at the `chat-models-v1` release of
`idawud/UK-Pronunciation-Coach-models`, which **does not exist**. Until it is
published, Download in a normal build fails with "the file is not on the server yet"
and Chat cannot start. Nothing has been uploaded. The speech model is 286,930,831
bytes (the plan guessed about 160 MB). To publish, after fetching:

```bash
gh release create chat-models-v1 ~/.cache/speech-coach/chat-models/release/* \
  --repo idawud/UK-Pronunciation-Coach-models \
  --title "Chat speech recognition model" \
  --notes "Moonshine base-en int8 (MIT), as packaged by sherpa-onnx (Apache-2.0)."
```
