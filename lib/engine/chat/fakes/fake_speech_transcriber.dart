import 'dart:async';

import '../../../core/contracts/live_recognition.dart';
import '../../../core/models/audio_clip.dart';
import '../../../core/models/segment.dart';
import '../asr/speech_transcriber.dart';
import '../chat_errors.dart';

/// [SpeechTranscriber] that "hears" [text] whatever the audio is.
class FakeSpeechTranscriber implements SpeechTranscriber {
  /// Creates the fake.
  FakeSpeechTranscriber({
    this.available = true,
    this.text = 'I recommend we start small',
  });

  /// Returned by [isAvailable]; [load] throws when false.
  bool available;

  /// What every recording is recognised as.
  String text;

  /// Whether [load] has succeeded since the last [unload].
  bool loaded = false;

  /// Whether [dispose] was called.
  bool disposed = false;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> load() async {
    if (!available) throw const ChatModelException('Not available');
    loaded = true;
  }

  @override
  TranscriptionSession startSession() => FakeTranscriptionSession(text);

  @override
  Future<Transcript> transcribeClip(
    AudioClip clip,
    List<Segment> regions,
  ) async => Transcript([
    for (final (i, region) in regions.indexed)
      TranscribedRegion(region: region, text: i == 0 ? text : ''),
  ]);

  @override
  Future<void> unload() async => loaded = false;

  @override
  Future<void> dispose() async {
    loaded = false;
    disposed = true;
  }
}

/// A session of [FakeSpeechTranscriber]: the first block reveals the text.
class FakeTranscriptionSession implements TranscriptionSession {
  /// Creates a session that recognises [text].
  FakeTranscriptionSession(this.text);

  /// What will be recognised.
  final String text;

  final _partial = StreamController<String>.broadcast();
  int _samples = 0;

  /// Whether [cancel] was called.
  bool cancelled = false;

  @override
  void add(LiveAudioBlock block) {
    if (_partial.isClosed) return;
    if (_samples == 0 && block.samples.isNotEmpty) _partial.add(text);
    _samples += block.samples.length;
  }

  @override
  Stream<String> get partialText => _partial.stream;

  @override
  Future<Transcript> finish() async {
    await _partial.close();
    if (_samples == 0) return const Transcript([]);
    return Transcript([
      TranscribedRegion(
        region: Segment(
          start: Duration.zero,
          end: Duration(microseconds: _samples * 1000000 ~/ 16000),
        ),
        text: text,
      ),
    ]);
  }

  @override
  void cancel() {
    cancelled = true;
    _partial.close().ignore();
  }
}
