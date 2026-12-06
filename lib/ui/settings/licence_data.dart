/// Models, dictionaries, voices, content and fonts that ship with the app, shown on the
/// Licences page. Seeded from the "Shipped in the app" table in docs/licences.md: keep
/// the two in step when a component lands or changes. Dart packages are listed
/// separately by Flutter's `showLicensePage`.
library;

/// Kind of shipped component, in the order the Licences page shows them.
enum LicenceKind {
  /// Speech models.
  model('Speech models'),

  /// Pronunciation dictionaries.
  dictionary('Dictionaries'),

  /// Text-to-speech voices.
  voice('Voices'),

  /// Reading passages.
  content('Reading passages'),

  /// Native engines bundled as libraries.
  engine('Engines'),

  /// Fonts.
  font('Fonts');

  const LicenceKind(this.title);

  /// Section heading.
  final String title;
}

/// One shipped component and its licence.
class LicenceEntry {
  /// Creates an entry.
  const LicenceEntry({
    required this.kind,
    required this.name,
    required this.licence,
    required this.source,
    this.note,
  });

  /// Section.
  final LicenceKind kind;

  /// What it is.
  final String name;

  /// Licence name (SPDX-style where possible).
  final String licence;

  /// Where it comes from.
  final String source;

  /// Attribution or other note, if any.
  final String? note;
}

/// Every shipped model, dictionary, voice, content set, engine and font.
const List<LicenceEntry> shippedLicences = [
  LicenceEntry(
    kind: LicenceKind.model,
    name: 'Light phoneme model (bundled)',
    licence: 'Apache-2.0',
    source:
        'facebook/wav2vec2-lv-60-espeak-cv-ft, reduced to 6 layers and '
        'distilled for this app',
    note:
        'Trained in part on the CSTR VCTK Corpus (University of Edinburgh), '
        'CC BY 4.0.',
  ),
  LicenceEntry(
    kind: LicenceKind.model,
    name: 'Full phoneme model (optional download)',
    licence: 'Apache-2.0',
    source: 'facebook/wav2vec2-lv-60-espeak-cv-ft, converted to ONNX',
    note:
        'Downloaded once over Wi-Fi, only if you choose to, from '
        'github.com/idawud/UK-Pronunciation-Coach-models.',
  ),
  LicenceEntry(
    kind: LicenceKind.model,
    name: 'Moonshine speech recognition model (optional download)',
    licence: 'MIT',
    source: 'usefulsensors/moonshine, base English, int8 export by sherpa-onnx',
    note:
        'Copyright (c) 2024 Useful Sensors. Used by Chat; full licence text '
        'under Open-source packages.',
  ),
  LicenceEntry(
    kind: LicenceKind.model,
    name: 'Qwen2.5 conversation model (optional download)',
    licence: 'Apache-2.0',
    source: 'Qwen/Qwen2.5-1.5B-Instruct-GGUF, Q4_K_M',
    note:
        'Copyright 2024 Alibaba Cloud. Writes the questions in Chat '
        'on your phone; full licence text under Open-source packages.',
  ),
  LicenceEntry(
    kind: LicenceKind.model,
    name: 'Silero VAD (speech detection)',
    licence: 'MIT',
    source: 'snakers4/silero-vad v6.2',
    note: 'Copyright (c) 2020-present Silero Team.',
  ),
  LicenceEntry(
    kind: LicenceKind.dictionary,
    name: 'Britfone British English pronunciation dictionary',
    licence: 'MIT',
    source: 'Britfone 3.0.1, github.com/JoseLlarena/Britfone',
    note:
        'Copyright (c) 2017 Jose Llarena. Also the source of the passage, '
        'minimal-pair and alternative pronunciations.',
  ),
  LicenceEntry(
    kind: LicenceKind.dictionary,
    name: 'Open English WordNet 2025 (definitions and examples)',
    licence: 'CC-BY-4.0 and WordNet License',
    source: 'github.com/globalwordnet/english-wordnet',
    note:
        'Copyright (c) 2019-present The Open English WordNet Team. Includes '
        'Princeton WordNet data, Copyright Princeton University. Filtered, '
        'shortened and partly reordered and reworded for this app.',
  ),
  LicenceEntry(
    kind: LicenceKind.voice,
    name: "Your phone's English (UK) text-to-speech voice",
    licence: 'Provided by your device',
    source: 'Android or iOS system voices; not bundled with the app',
  ),
  LicenceEntry(
    kind: LicenceKind.content,
    name: 'Passages and minimal pairs for reading practice',
    licence: 'Original or public domain',
    source: 'Written for this app',
    note: 'Three passages quote traditional public-domain tongue-twisters.',
  ),
  LicenceEntry(
    kind: LicenceKind.engine,
    name: 'ONNX Runtime',
    licence: 'MIT',
    source: 'Microsoft, github.com/microsoft/onnxruntime',
    note: 'Runs the speech models on your phone.',
  ),
  LicenceEntry(
    kind: LicenceKind.engine,
    name: 'sherpa-onnx (speech recognition for Chat)',
    licence: 'Apache-2.0',
    source: 'github.com/k2-fsa/sherpa-onnx',
    note: 'Turns what you say in a conversation into text on your phone.',
  ),
  LicenceEntry(
    kind: LicenceKind.engine,
    name: 'llamadart and llama.cpp (conversation model for Chat)',
    licence: 'MIT',
    source: 'github.com/leehack/llamadart, github.com/ggml-org/llama.cpp',
    note:
        'Copyright (c) 2024 Jhin Lee; Copyright (c) 2023-2026 The ggml authors. '
        'Runs the conversation model on your phone.',
  ),
  LicenceEntry(
    kind: LicenceKind.engine,
    name: 'Java core library backports (Android)',
    licence: 'GPL-2.0 with the Classpath Exception',
    source: 'Google desugar_jdk_libs (from OpenJDK)',
    note:
        'Used by the notifications plug-in for daily reminders. Source: '
        'github.com/google/desugar_jdk_libs',
  ),
  LicenceEntry(
    kind: LicenceKind.font,
    name: 'Noto Sans (text and IPA symbols)',
    licence: 'SIL Open Font License 1.1',
    source: 'Noto Project (Google Fonts), bundled with the app',
    note: 'Full licence text under Open-source packages.',
  ),
  LicenceEntry(
    kind: LicenceKind.font,
    name: 'Material Icons',
    licence: 'Apache-2.0',
    source: 'Google, bundled by Flutter',
  ),
  LicenceEntry(
    kind: LicenceKind.font,
    name: 'Fallback text fonts',
    licence: 'Provided by your device',
    source:
        'System fonts (Roboto on Android, San Francisco on iOS) for '
        'characters Noto Sans lacks; not bundled',
  ),
];
