/// [RecognitionEngine] on sherpa-onnx (Apache-2.0) with a Moonshine model.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'recognition_engine.dart';
import 'region_segmenter.dart';

/// Recognition threads: two, so that the UI and audio keep their cores.
const int recognitionThreads = 2;

/// The loaded recogniser.
class SherpaRecognitionEngine implements RecognitionEngine {
  SherpaRecognitionEngine._(this._recognizer);

  /// Loads [files]. [libraryDirectory] says where the sherpa library is (host tests
  /// only; on a phone it is found by name).
  factory SherpaRecognitionEngine.open(
    MoonshineFiles files, {
    String? libraryDirectory,
  }) {
    // Checked here: some bad inputs make the native library stop the process.
    for (final path in [
      files.preprocessor,
      files.encoder,
      files.uncachedDecoder,
      files.cachedDecoder,
      files.tokens,
    ]) {
      if (!File(path).existsSync()) {
        throw FileSystemException('Model file missing', path);
      }
    }
    // Once per isolate.
    sherpa.initBindings(libraryDirectory);
    return SherpaRecognitionEngine._(
      sherpa.OfflineRecognizer(
        sherpa.OfflineRecognizerConfig(
          model: sherpa.OfflineModelConfig(
            moonshine: sherpa.OfflineMoonshineModelConfig(
              preprocessor: files.preprocessor,
              encoder: files.encoder,
              uncachedDecoder: files.uncachedDecoder,
              cachedDecoder: files.cachedDecoder,
            ),
            tokens: files.tokens,
            numThreads: recognitionThreads,
            debug: false,
          ),
        ),
      ),
    );
  }

  final sherpa.OfflineRecognizer _recognizer;

  /// The app's opener (sendable to the recognition isolate).
  static RecognitionEngine opener(MoonshineFiles files) =>
      SherpaRecognitionEngine.open(files);

  @override
  String decode(Float32List samples) {
    final stream = _recognizer.createStream();
    try {
      stream.acceptWaveform(samples: samples, sampleRate: chatSampleRate);
      _recognizer.decode(stream);
      return _recognizer.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  }

  @override
  void free() => _recognizer.free();
}
