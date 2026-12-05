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
- sherpa's build keeps the NNAPI and XNNPACK providers, and its libraries are aligned
  for 16 KB pages.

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
