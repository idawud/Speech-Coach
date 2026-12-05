/// Speech to text for Chat. Pure Dart.
library;

import '../../../core/contracts/live_recognition.dart';
import '../../../core/models/audio_clip.dart';
import '../../../core/models/segment.dart';
import '../analysis/tokens.dart';

/// The words recognised in one stretch of speech.
class TranscribedRegion {
  /// Creates the region.
  const TranscribedRegion({required this.region, required this.text});

  /// Where it is in the turn's recording.
  final Segment region;

  /// What was recognised; may be empty.
  final String text;
}

/// What was recognised in one turn.
class Transcript {
  /// Creates a transcript from [regions], in time order.
  const Transcript(this.regions);

  /// The stretches of speech.
  final List<TranscribedRegion> regions;

  /// The whole turn.
  String get text =>
      regions.map((r) => r.text.trim()).where((t) => t.isNotEmpty).join(' ');

  /// The words of [text], as the analysis counts them.
  List<String> get tokens => tokenize(text);
}

/// Recognises speech on the phone.
abstract interface class SpeechTranscriber {
  /// Whether the model is on the phone and usable.
  Future<bool> isAvailable();

  /// Loads the model. Throws `ChatModelException` when it cannot.
  Future<void> load();

  /// Starts recognising a recording while it is being made.
  TranscriptionSession startSession();

  /// Recognises a finished [clip] in one go, region by region.
  Future<Transcript> transcribeClip(AudioClip clip, List<Segment> regions);

  /// Frees the memory; [load] may be called again.
  Future<void> unload();

  /// Releases everything. The transcriber must not be used afterwards.
  Future<void> dispose();
}

/// Recognition of one recording in progress.
abstract interface class TranscriptionSession {
  /// Adds the next block of the recording.
  void add(LiveAudioBlock block);

  /// The text so far, each time it grows.
  Stream<String> get partialText;

  /// Recognises what is left and returns the whole turn.
  Future<Transcript> finish();

  /// Drops the recording.
  void cancel();
}
