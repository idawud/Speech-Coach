/// Providers of Chat's speech-pattern notes (phase 5).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../engine/chat/analysis/pattern_validation.dart';
import '../../../engine/chat/patterns/turn_pattern_source.dart';

/// Whether speech-pattern detection is switched on for everyone
/// ([kSpeechPatternDetectionValidated]). Tests override it to try both values.
final speechPatternDetectionProvider = Provider<bool>(
  (ref) => kSpeechPatternDetectionValidated,
);

/// Finds the sounds in an answer's recording, on the app's phoneme model.
///
/// With no model loaded it uses the tier Read would (Settings' choice, else the full
/// model when it is on the phone), never `recommendedTier()`, which can run a
/// benchmark.
final turnPatternSourceProvider = Provider<TurnPatternSource>((ref) {
  final recognizer = ref.watch(phonemeRecognizerProvider);
  return PhonemeEventSource(
    recognizer,
    preferredTier: () async => preferredTier(
      recognizer,
      await ref.read(progressRepositoryProvider).profile(),
    ),
  );
});
