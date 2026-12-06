/// Hears the sounds in one answer's recording. The only place Chat runs the
/// phoneme model.
///
/// Privacy: the recording is read only here and is deleted by the caller as soon as
/// [TurnPatternSource.eventsFor] has answered (or at once on cancel or error). A long
/// answer is cut into pieces, each written beside the clip and deleted straight
/// after the model has run on it (also on error and cancel). What leaves here is a
/// list of sounds with times.
///
/// Memory: wav2vec2's attention grows with the square of the audio length, so an
/// answer longer than [maxWholeClip] is run in pieces of [pieceSeconds] with
/// [contextSeconds] of extra audio each side (dropped from the result), and the
/// frames are joined before decoding, so a repeated sound across a cut is still
/// seen. The model (about 90 MB for the light tier, 355 MB for the full one, on
/// disk) is the app's shared one, loaded on first use and left loaded, as Read does.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/contracts/phoneme_recognizer.dart';
import '../../../core/models/audio_clip.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/phoneme_posteriors.dart';
import '../../audio/wav.dart';
import '../../runtime/audio_input.dart';
import '../analysis/phoneme_events.dart';

/// Finds the sounds in a recording.
abstract interface class TurnPatternSource {
  /// The sounds heard in [clip], or null when they could not be found. Never
  /// throws. [isCancelled] is checked between pieces: once it says true the work
  /// stops and the result is null.
  Future<List<PhonemeEvent>?> eventsFor(
    AudioClip clip, {
    bool Function()? isCancelled,
  });
}

/// Seconds of audio the model runs on at a time.
const int pieceSeconds = 15;

/// Extra seconds of audio the model sees on each side of a piece.
const int contextSeconds = 1;

/// Clips up to this long are run in one go.
const Duration maxWholeClip = Duration(seconds: 18);

const int _rate = 16000;
const int _frameSamples = 320;
const int _frameWindow = 400;

int _framesFor(int samples) =>
    samples < _frameWindow ? 1 : (samples - _frameWindow) ~/ _frameSamples + 1;

/// Reads a clip's samples and holds the short-lived pieces of a long one.
abstract interface class ClipAudio {
  /// The samples of the WAV at [path].
  Future<Float32List> read(String path);

  /// Writes [samples] as a WAV next to [clipPath] and returns its path.
  Future<String> writePiece(String clipPath, int index, Float32List samples);

  /// Deletes a piece; never throws.
  Future<void> delete(String path);
}

/// [ClipAudio] on files.
class FileClipAudio implements ClipAudio {
  /// Creates the file-backed store.
  const FileClipAudio();

  @override
  Future<Float32List> read(String path) async =>
      decodeWav(await File(path).readAsBytes()).samples;

  @override
  Future<String> writePiece(
    String clipPath,
    int index,
    Float32List samples,
  ) async {
    final path = '$clipPath.piece$index.wav';
    await File(path).writeAsBytes(encodePcm16Wav(samples), flush: true);
    return path;
  }

  @override
  Future<void> delete(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } on Object catch (e) {
      debugPrint('Chat: a piece of audio was not removed ($e).');
    }
  }
}

/// [TurnPatternSource] on the app's phoneme recognizer.
class PhonemeEventSource implements TurnPatternSource {
  /// Uses [recognizer], whose model runs in its own isolate.
  PhonemeEventSource(
    this.recognizer, {
    this.audio = const FileClipAudio(),
    this.preferredTier,
  });

  /// The tier the app wants (Settings' choice, else the full tier when it is on the
  /// phone), found without any benchmark. Null: the light tier.
  final Future<ModelTier> Function()? preferredTier;

  /// The app's phoneme model.
  final PhonemeRecognizer recognizer;

  /// Where pieces of long clips come from and go.
  final ClipAudio audio;

  /// Tier to use: the one already loaded (so Read's model is not replaced and the
  /// two tiers are never both loaded); else the preferred one, if its model is on
  /// the phone; else the light one, which always is. `recommendedTier()` is never
  /// asked: it may time a benchmark, which must not happen mid-conversation.
  Future<ModelTier> _tier() async {
    final loaded = recognizer.loadedTier;
    if (loaded != null) return loaded;
    try {
      final wanted = await preferredTier?.call();
      if (wanted != null && await recognizer.isTierAvailable(wanted)) {
        return wanted;
      }
    } on Object catch (e) {
      debugPrint('Chat: the preferred model tier was not used ($e).');
    }
    return ModelTier.light;
  }

  @override
  Future<List<PhonemeEvent>?> eventsFor(
    AudioClip clip, {
    bool Function()? isCancelled,
  }) async {
    bool cancelled() => isCancelled?.call() ?? false;
    try {
      await recognizer.load(await _tier());
      if (cancelled()) return null;
      final posteriors = clip.duration <= maxWholeClip
          ? await recognizer.recognise(clip)
          : await _inPieces(clip, cancelled);
      if (posteriors == null || cancelled()) return null;
      return await decodePhonemesYielding(posteriors);
    } on Object catch (e) {
      debugPrint('Chat: the sounds in an answer were not analysed ($e).');
      return null;
    }
  }

  Future<PhonemePosteriors?> _inPieces(
    AudioClip clip,
    bool Function() cancelled,
  ) async {
    final samples = await audio.read(clip.path);
    final total = samples.length;
    final totalFrames = _framesFor(total);
    final core = pieceSeconds * _rate, context = contextSeconds * _rate;
    final joined = <Float32List>[];
    PhonemePosteriors? first;
    for (var start = 0, i = 0; start < total; start += core, i++) {
      if (cancelled()) return null;
      final end = start + core < total ? start + core : total;
      final lo = start > context ? start - context : 0;
      final hi = end + context < total ? end + context : total;
      final path = await audio.writePiece(
        clip.path,
        i,
        Float32List.sublistView(samples, lo, hi),
      );
      final PhonemePosteriors piece;
      try {
        piece = await recognizer.recognise(
          AudioClip(
            path: path,
            duration: Duration(microseconds: (hi - lo) * 1000000 ~/ _rate),
          ),
        );
      } finally {
        await audio.delete(path);
      }
      if (piece.frames.isEmpty) return null;
      first ??= piece;
      // Keep this piece's own frames; the context frames belong to its neighbours.
      final from = start ~/ _frameSamples;
      final to = end >= total ? totalFrames : end ~/ _frameSamples;
      final offset = from - lo ~/ _frameSamples;
      for (var g = 0; g < to - from; g++) {
        final j = offset + g;
        joined.add(
          piece.frames[j < piece.frames.length ? j : piece.frames.length - 1],
        );
      }
    }
    if (first == null) return null;
    return first.copyWith(frames: joined);
  }
}
