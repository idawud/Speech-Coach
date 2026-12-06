/// Hears the sounds in one answer's recording. The only place Chat runs the
/// phoneme model.
///
/// Privacy: the recording is read only by [PhonemeRecognizer.recognise] and is
/// deleted by the caller as soon as [PhonemeEventSource.eventsFor] has answered (or
/// at once on cancel or error). What leaves here is a list of sounds with times.
///
/// Memory: the model (about 90 MB for the light tier, 355 MB for the full one, on
/// disk; roughly twice that loaded) is the app's shared one, loaded on first use and
/// left loaded, as Read does. It sits beside the speech model, so a phone short of
/// memory should not run this; see docs/handoff/chat-phase5.md.
library;

import 'package:flutter/foundation.dart';

import '../../../core/contracts/phoneme_recognizer.dart';
import '../../../core/models/audio_clip.dart';
import '../../../core/models/enums.dart';
import '../analysis/phoneme_events.dart';

/// Finds the sounds in a recording.
abstract interface class TurnPatternSource {
  /// The sounds heard in [clip], or null when they could not be found. Never
  /// throws.
  Future<List<PhonemeEvent>?> eventsFor(AudioClip clip);
}

/// [TurnPatternSource] on the app's phoneme recognizer.
class PhonemeEventSource implements TurnPatternSource {
  /// Uses [recognizer], whose model runs in its own isolate.
  PhonemeEventSource(this.recognizer);

  /// The app's phoneme model.
  final PhonemeRecognizer recognizer;

  /// Tier to use: the one already loaded (so Read's model is not replaced), else the
  /// tier this phone is advised to use if it is on the phone, else the light one.
  Future<ModelTier> _tier() async {
    final loaded = recognizer.loadedTier;
    if (loaded != null) return loaded;
    final advised = await recognizer.recommendedTier();
    return await recognizer.isTierAvailable(advised)
        ? advised
        : ModelTier.light;
  }

  @override
  Future<List<PhonemeEvent>?> eventsFor(AudioClip clip) async {
    try {
      await recognizer.load(await _tier());
      final posteriors = await recognizer.recognise(clip);
      return await decodePhonemesYielding(posteriors);
    } on Object catch (e) {
      debugPrint('Chat: the sounds in an answer were not analysed ($e).');
      return null;
    }
  }
}
