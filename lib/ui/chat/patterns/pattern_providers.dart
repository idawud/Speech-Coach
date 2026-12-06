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
final turnPatternSourceProvider = Provider<TurnPatternSource>(
  (ref) => PhonemeEventSource(ref.watch(phonemeRecognizerProvider)),
);
