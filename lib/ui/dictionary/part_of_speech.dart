/// The reader-facing name of a dictionary part of speech (`n`, `v`, `a`, `r`).
String partOfSpeechLabel(String code) => switch (code) {
  'n' => 'noun',
  'v' => 'verb',
  'a' => 'adjective',
  'r' => 'adverb',
  _ => code,
};
