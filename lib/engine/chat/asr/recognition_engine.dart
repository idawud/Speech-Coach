/// One loaded speech recognition model. Pure Dart.
library;

import 'dart:typed_data';

/// The files of a Moonshine model.
class MoonshineFiles {
  /// Creates the set.
  const MoonshineFiles({
    required this.preprocessor,
    required this.encoder,
    required this.uncachedDecoder,
    required this.cachedDecoder,
    required this.tokens,
  });

  /// The files as `assets/models/chat_manifest.json` names them, in [directory].
  factory MoonshineFiles.inDirectory(String directory) => MoonshineFiles(
    preprocessor: '$directory/preprocess.onnx',
    encoder: '$directory/encode.int8.onnx',
    uncachedDecoder: '$directory/uncached_decode.int8.onnx',
    cachedDecoder: '$directory/cached_decode.int8.onnx',
    tokens: '$directory/tokens.txt',
  );

  /// Paths of the model's parts.
  final String preprocessor, encoder, uncachedDecoder, cachedDecoder, tokens;
}

/// Synchronous recognition; only ever used inside the recognition isolate.
abstract interface class RecognitionEngine {
  /// The words in 16 kHz mono [samples] in [-1, 1].
  String decode(Float32List samples);

  /// Frees native memory. The engine must not be used afterwards.
  void free();
}

/// Loads a model. Must be sendable to the recognition isolate (a top-level or static
/// function, or a closure capturing only sendable values).
typedef RecognitionEngineOpener = RecognitionEngine Function(
  MoonshineFiles files,
);
