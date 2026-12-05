// Running the real recogniser on the developer's computer: sherpa-onnx's desktop
// libraries from the pub cache and the model cached by tools/models/chat/fetch.py.
import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:speech_coach/core/contracts/live_recognition.dart';
import 'package:speech_coach/engine/audio/silero_vad.dart';
import 'package:speech_coach/engine/audio/vad.dart';
import 'package:speech_coach/engine/chat/asr/recognition_engine.dart';
import 'package:speech_coach/engine/chat/asr/sherpa_engine.dart';
import 'package:speech_coach/engine/chat/asr/speech_transcriber.dart';

/// The directory holding sherpa-onnx's libraries for this computer, or null.
String? sherpaLibraryDirectory() {
  final (package, folder) = Platform.isWindows
      ? ('sherpa_onnx_windows', 'windows/x64')
      : Platform.isLinux
      ? ('sherpa_onnx_linux', 'linux/x64')
      : (null, null);
  final config = File('.dart_tool/package_config.json');
  if (package == null || !config.existsSync()) return null;
  final json = jsonDecode(config.readAsStringSync()) as Map<String, dynamic>;
  for (final p in json['packages'] as List<dynamic>) {
    final pkg = p as Map<String, dynamic>;
    if (pkg['name'] != package) continue;
    final root = Uri.parse(pkg['rootUri'] as String);
    final dir = Directory.fromUri(
      root.isAbsolute ? root : config.parent.uri.resolveUri(root),
    );
    final lib = Directory('${dir.path}/$folder');
    return lib.existsSync() ? lib.absolute.path : null;
  }
  return null;
}

String _onnxRuntime(String libraryDirectory) =>
    '$libraryDirectory/${Platform.isWindows ? 'onnxruntime.dll' : 'libonnxruntime.so'}';

/// The cached speech model's folder (`CHAT_MODEL_CACHE` or
/// `~/.cache/speech-coach/chat-models`), or null when it has not been fetched.
String? cachedAsrModelDirectory() {
  final env = Platform.environment;
  final home = env['HOME'] ?? env['USERPROFILE'];
  final cache =
      env['CHAT_MODEL_CACHE'] ??
      (home == null ? null : '$home/.cache/speech-coach/chat-models');
  if (cache == null) return null;
  final dir = '$cache/moonshine-base-en-int8';
  return File('$dir/encode.int8.onnx').existsSync() ? dir : null;
}

/// An opener for the recognition isolate that loads this computer's libraries.
RecognitionEngineOpener hostOpener(String libraryDirectory) => (files) {
  // Windows has an older onnxruntime.dll in System32: load sherpa's first.
  if (Platform.isWindows) {
    ffi.DynamicLibrary.open(_onnxRuntime(libraryDirectory));
  }
  return SherpaRecognitionEngine.open(
    files,
    libraryDirectory: libraryDirectory,
  );
};

/// The app's voice detector, on sherpa's ONNX Runtime.
VadBackend hostVad(String libraryDirectory) => SileroVadBackend(
  File('assets/models/silero_vad.onnx').readAsBytesSync(),
  libraryPath: _onnxRuntime(libraryDirectory),
);

/// Feeds [samples] (16 kHz mono) to a live session as the recorder does: block by
/// block with the voice detector's probabilities, without waiting for real time.
Future<Transcript> recogniseLive(
  SpeechTranscriber transcriber,
  VadBackend vad,
  Float32List samples,
) async {
  final model = vad.open();
  final session = transcriber.startSession();
  try {
    final size = model.chunkSamples;
    for (var at = 0; at < samples.length; at += size) {
      final block = samples.sublist(at, min(at + size, samples.length));
      session.add(
        LiveAudioBlock(
          block,
          speechProbabilities: [if (block.length == size) model.process(block)],
          speechChunkSamples: size,
        ),
      );
    }
  } finally {
    model.close();
  }
  return session.finish();
}
