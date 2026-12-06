# Licences

Every model, dictionary, voice and font that ships in the app must be listed here with
its licence and source; the CI `licences` job fails if a file under `assets/models/`,
`assets/voices/` or a dictionary under `assets/content/` is not named on this page.
Only Apache-2.0, MIT, BSD or similarly permissive licences may ship. Never GPL / AGPL;
never BEEP or any research-only / non-commercial lexicon. U4's Licences page lists
everything in the "Shipped" table.

## Shipped in the app

| Component | File(s) | Licence | Source | Added by |
| --- | --- | --- | --- | --- |
| Light phoneme model (bundled; Release asset `models-v1`) | `light-model.onnx`, `light-vocab.json` | Apache-2.0 (derived from facebook/wav2vec2-lv-60-espeak-cv-ft, Apache-2.0: pre-trained on LibriLight, fine-tuned on Common Voice CC0); distilled on CSTR VCTK Corpus audio, CC-BY-4.0, attribution: "Trained in part on the CSTR VCTK Corpus (University of Edinburgh), CC BY 4.0" | 6-layer copy of the full model distilled on CPU in-house (docs/models.md, "Light tier without GPU"). | A4 / A2 |
| Full phoneme model, optional download | `full-model.onnx`, `full-vocab.json` | Apache-2.0 | facebook/wav2vec2-lv-60-espeak-cv-ft, re-exported to ONNX + uint8 quantised (docs/models.md) | A4 / A2 |
| Moonshine base English, int8 (Chat speech recognition; optional download, planned Release asset `chat-models-v1`, never bundled or committed) | `moonshine-base-en-int8`: `preprocess.onnx`, `encode.int8.onnx`, `uncached_decode.int8.onnx`, `cached_decode.int8.onnx`, `tokens.txt`, `LICENSE` (286,930,831 B; SHA-256 in `assets/models/chat_manifest.json`); licence text also in `assets/content/MOONSHINE_LICENSE.txt` | MIT, Copyright (c) 2024 Useful Sensors | [usefulsensors/moonshine](https://github.com/usefulsensors/moonshine) (its licence file puts the English Base model under MIT; the non-commercial community licence covers only some other languages, checked 2026-12-05), ONNX int8 export from [k2-fsa/sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx/releases/tag/asr-models) `sherpa-onnx-moonshine-base-en-int8.tar.bz2` | chat |
| Silero VAD v6.2 (speech detection) | `assets/models/silero_vad.onnx` (2,327,524 B, SHA-256 `1a153a22f4509e292a94e67d6f9b85e8deb25b4988682b7e174c65279d8788e3`; committed, the one model small enough for git) | MIT (Copyright (c) 2020-present Silero Team) | github.com/snakers4/silero-vad, tag v6.2, `src/silero_vad/data/silero_vad.onnx`; runs on the ONNX Runtime below | A1 / I1 |
| ONNX Runtime (native library) | Android: `libonnxruntime.so` 1.28.2, the copy shipped inside `sherpa_onnx_android_*` 2.0.3 (Microsoft's `onnxruntime-android` AAR is excluded, docs/chat-spike.md); iOS: `onnxruntime-objc` / `onnxruntime-c` 1.23.0 pods and the copy linked into sherpa-onnx's `SherpaOnnxC.xcframework` | MIT | microsoft/onnxruntime, via the `onnxruntime_v2` (MIT) and `sherpa_onnx` (Apache-2.0) plug-ins | A2 / chat |
| sherpa-onnx 2.0.3 (Chat speech recognition engine) | `libsherpa-onnx-c-api.so`, `libsherpa-onnx-cxx-api.so` (Android), `SherpaOnnxC.xcframework` (iOS) | Apache-2.0. Its build also fetches kaldi-native-fbank, kaldi-native-io, kaldi-decoder, kaldifst, kaldi-hmm-gmm, OpenFst, simple-sentencepiece (Apache-2.0), kissfft, hclust-cpp (BSD), utf8proc and nlohmann/json (MIT). eSpeak NG (GPL) and piper-phonemize were removed in 2.0.0 and the shipped libraries contain no eSpeak symbols (checked 2026-12-05) | [k2-fsa/sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) tag v2.0.3, pub.dev `sherpa_onnx` 2.0.3 | chat |
| Qwen2.5-1.5B-Instruct, Q4_K_M GGUF (Chat conversation model; optional download, planned Release asset `chat-models-v1`, never bundled or committed) | `qwen2.5-1.5b-instruct-q4_k_m`: `qwen2.5-1.5b-instruct-q4_k_m.gguf`, `LICENSE` (1,117,332,079 B; SHA-256 in `assets/models/chat_manifest.json`); licence text also in `assets/content/QWEN_LICENSE.txt` | Apache-2.0, Copyright 2024 Alibaba Cloud (the model card of Qwen/Qwen2.5-1.5B-Instruct-GGUF says `license: apache-2.0`; only the 3B and 72B sizes use the Qwen licence; checked 2026-12-06) | [Qwen/Qwen2.5-1.5B-Instruct-GGUF](https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF) at commit `91cad51170dc346986eccefdc2dd33a9da36ead9`, file `qwen2.5-1.5b-instruct-q4_k_m.gguf` | chat |
| llamadart 0.25.1 and llama.cpp (Chat conversation engine) | `libllamadart.so`, `libllama.so`, `libggml*.so` (Android arm64, CPU backend only; `pubspec.yaml` `hooks.user_defines`); licence text of llama.cpp in `assets/content/LLAMACPP_LICENSE.txt` | MIT (llamadart: Copyright (c) 2024 Jhin Lee; llama.cpp and ggml: Copyright (c) 2023-2026 The ggml authors). The default build also adds LiteRT-LM, Vulkan and WebGPU backends; they are switched off to stay under 150 MB (docs/chat-spike.md). The shipped libraries also contain vendored cpp-httplib (MIT) and nlohmann/json (MIT), found by scanning their bytes; no stb, miniaudio or other vendored code was found | [leehack/llamadart](https://github.com/leehack/llamadart), pub.dev `llamadart` 0.25.1; [ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) | chat |
| Britfone 3.0.1 British English dictionary (normalised to the app's SSBE spelling; also the source of the phonemes in the passages, minimal pairs and alternatives) | `assets/content/britfone.v1.tsv`, `assets/content/BRITFONE_LICENSE.txt`, `assets/content/alternatives.v1.json` | MIT, Copyright (c) 2017 Jose Llarena | [JoseLlarena/Britfone](https://github.com/JoseLlarena/Britfone) at `1062be1`; source copy in `tools/content/britfone/` | C1 |
| Open English WordNet 2025: dictionary definitions and example sentences (Dictionary tab, word of the day) | `assets/content/dictionary.v2.txt`, `assets/content/DICTIONARY_LICENSE.txt` | CC-BY-4.0, Copyright (c) 2019-present The Open English WordNet Team, **and** the WordNet License of the underlying Princeton data ("WordNet 3.1 Copyright 2011 by Princeton University"; `WNDB_License.txt` of the release). Attribution to both; no share-alike. **Owner-approved (2026-12-05).** | [globalwordnet/english-wordnet](https://github.com/globalwordnet/english-wordnet) release `2025-edition`, `english-wordnet-2025.xml.gz`, SHA-256 `9ca6d1dcb75f822fdd66617f7d9da48142ace38dd544d6ad5e2feca1674ad3fe` (downloaded by `tools/content/dictionary/fetch.py`, not committed). Modified: filtered to single and hyphenated words, limited to 4 senses and shortened, with a table of inflected forms added; for some words of the day another sense is shown first or the definition is project-written (`tools/content/dictionary/wotd_overrides.txt`). The word-of-the-day list (`tools/content/dictionary/wotd_words.txt`) and the list of everyday words kept out of it (`common_words.txt`) are hand-written for this app, not taken from any frequency list or word list | dictionary |
| Passages (120 + 3 placement) and minimal pairs | `assets/content/passages.v1.json`, `assets/content/minimal_pairs.json` | Original writing for this app; 3 passages quote traditional public-domain tongue-twisters (see `assets/content/SOURCES.md`). Phonemes from Britfone (MIT); 93 words not in Britfone transcribed with eSpeak NG at build time and reviewed (`tools/content/review.md`) | in-house | C1 |
| Noto Sans Regular (IPA-capable UI font, family `NotoSansIPA`) | `assets/fonts/NotoSans-Regular.ttf` (licence text: `assets/fonts/NotoSans-OFL.txt`) | SIL Open Font License 1.1 | notofonts/latin-greek-cyrillic (Google Fonts / Noto Project), SHA-256 478c558e…3823 | U1 |
| _Piper en_GB voice (optional, off by default; not bundled yet)_ | _planned: `en_GB-cori-medium.onnx` + `.onnx.json` (63.5 MB), Release asset_ | weights MIT (rhasspy/piper-voices); training data public domain (LibriVox, Cori Samuel); trained from scratch, no restricted base checkpoint | rhasspy/piper-voices `en/en_GB/cori/medium`, by Bryce Beattie (brycebeattie.com/files/tts) | C4 |
| Java core library backports (Android only; flutter_local_notifications requires core library desugaring) | `com.android.tools:desugar_jdk_libs:2.1.4`, compiled into the APK's dex by D8/L8 (only the APIs missing at minSdk 29 are kept) | GPL-2.0 **with the Classpath Exception** (OpenJDK-derived). The exception lets it link into an app under any licence; it is the same licence as Android's own `java.*` classes. **Owner-approved exception to hard rule 4 (2026-10-20).** Source: [google/desugar_jdk_libs](https://github.com/google/desugar_jdk_libs) | Google, Maven `dl.google.com` | U4 |
| System text-to-speech voice | none (the phone's installed en-GB voice, used through flutter_tts, MIT) | platform | Android TextToSpeech / iOS AVSpeechSynthesizer | C4 |

Replace each _planned_ row with the real file names when the component lands.
Dart packages are checked automatically from `pubspec.lock`.

### Dart packages with an approved exception

The licence check reads MPL-2.0 as AGPL (the MPL text names the GNU Affero licence
as a possible "Secondary License"). These are allowed by name in
`tools/ci/licence_allowlist.txt`:

| Package | Licence | Pulled in by | Shipped? | Approved |
| --- | --- | --- | --- | --- |
| `dbus` 0.8.x | MPL-2.0 | `flutter_local_notifications_linux`, `connectivity_plus` (Linux implementation) | No: Linux desktop only; never compiled into the Android or iOS app | owner, 2026-10-20 |
| `nm` 0.6.x | MPL-2.0 | `connectivity_plus` (Linux implementation) | No: Linux desktop only | owner, 2026-10-20 |

Plug-ins added for reminders and the Wi-Fi check (all permissive):
`flutter_local_notifications` and its platform packages (BSD-3-Clause),
`timezone` (BSD-2-Clause, IANA tz data public domain), `flutter_timezone`
(Apache-2.0), `connectivity_plus` (BSD-3-Clause), and transitively `http`
(BSD-3-Clause), `xml` and `petitparser` (MIT).
"Send feedback" (R1) uses `url_launcher` and its platform packages (BSD-3-Clause)
to open a `mailto:` draft in the user's mail app; it makes no network call.

The Licences page (`lib/ui/settings/licence_data.dart`) lists every row of the table
above; the full texts of the Noto Sans OFL and Britfone's MIT licence are also added
to Flutter's "Open-source packages" page (`lib/ui/settings/bundled_licences.dart`).

## Dev-side only (never shipped)

| Tool | Licence | Used for |
| --- | --- | --- |
| eSpeak NG | GPL-3.0 | `tools/` only: IPA for words Britfone lacks (C1, flagged for review) and the speech in `test/fixtures/audio/` (W0). Called as a binary, never linked or bundled. |
| Roboto, Material Icons (test/fixtures/fonts) | Apache-2.0 | golden tests |
| DejaVu Sans (test/fixtures/fonts) | Bitstream Vera licence (permissive) | golden tests, IPA glyph fallback |
| pytest, pytest-cov, ruff, numpy | MIT / MIT / MIT / BSD-3-Clause | tools/ tests and scripts |
| CSTR VCTK Corpus 0.92 | CC-BY-4.0 | `tools/models/`: light-tier distillation audio, held-out PER and logits checks (A4). Data never shipped; only trained weights. |
| CSTR VCTK Corpus 0.92 (eval) | CC-BY-4.0 | `tools/eval/`: native eval set (250 clips, 5 Southern England speakers), never shipped (I2) |
| Britfone 3.0.1 (eval copy) | MIT | `tools/eval/lexicon.py`: pinned commit `1062be1`, downloaded, not committed (I2) |
| Kokoro-82M v1.0 (hexgrad; ONNX export by onnx-community) | Apache-2.0 | `tools/eval/synth/`: 8 British voices read the synthetic eval set; three `bm_george` reads are the e2e test clips in `test/e2e/fixtures/` (I1). Never shipped (I2; pins in `tools/eval/SOURCES.md`) |
| Piper en_GB-cori-medium / -high | MIT; public-domain LibriVox data | `tools/eval/synth/`: same use (I2) |
| Pillow | MIT-CMU (HPND) | `tools/release/icons.py`: renders the app icon, splash and store icons (R1) |
| fastlane (optional, CI only) | MIT | `release.yml`: upload to Play internal testing / TestFlight when switched on (R1) |
| torch, transformers, onnx, onnxruntime, safetensors, huggingface_hub, soundfile, pyarrow | BSD-3-Clause / Apache-2.0 / Apache-2.0 / MIT / Apache-2.0 / Apache-2.0 / BSD-3-Clause / Apache-2.0 | `tools/models/` export, quantisation, training (A4) |

## Piper en_GB voices reviewed (C4, 2026-10-19)

Checked each voice's MODEL_CARD in rhasspy/piper-voices, its dataset licence and the
licence of the checkpoint it was fine-tuned from (fine-tuning carries the base
model's training data into the weights). The repo's MIT tag covers the code and
packaging, not the training data. Mirrored in `lib/voice/piper/piper_voices.dart`.

| Voice | Dataset licence | Fine-tuned from | Verdict |
| --- | --- | --- | --- |
| cori (medium, high) | public domain (LibriVox) | none (from scratch) | **allowed** |
| alan (low) | mimic3 apope, "All Rights Reserved" | en_US ryan (RyanSpeech, CC BY-NC-SA 4.0) | not allowed |
| alan (medium) | mimic3 apope, "All Rights Reserved" | en_US lessac | not allowed |
| alba (medium) | CC BY 4.0 | en_US lessac | not allowed |
| aru (medium) | CC BY 4.0 | en_US lessac | not allowed |
| jenny_dioco (medium) | Jenny (Dioco): commercial use with attribution | en_US lessac | not allowed (a from-scratch Jenny by Bryce Beattie exists, but it is an Irish accent, not SSBE) |
| northern_english_male (medium) | CC BY-SA 4.0 (OpenSLR 83) | en_US lessac | not allowed (also not SSBE) |
| semaine (medium) | CC BY-NC-SA 4.0 | en_US lessac | not allowed |
| southern_english_female (low) | CC BY-SA 4.0 (OpenSLR 83) | en_US ryan (CC BY-NC-SA 4.0) | not allowed |
| vctk (medium) | CC BY 4.0 | en_US lessac | not allowed |

en_US lessac is trained on the Blizzard 2013 Lessac / Voice Factory data, whose
licence is "Research Purposes only" and explicitly excludes developing or selling
voice-synthesis products.

**Runtime constraint:** Piper voices expect eSpeak NG phonemes. sherpa-onnx's Piper
TTS builds and links eSpeak NG (GPL-3.0), so it cannot ship here (eSpeak NG is
allowed only in `tools/`). A Piper engine must phonemise without eSpeak (e.g.
Britfone IPA mapped onto the voice's `phoneme_id_map`) and run the `.onnx` on A2's
ONNX Runtime. See `docs/handoff/C4-voice.md`.
