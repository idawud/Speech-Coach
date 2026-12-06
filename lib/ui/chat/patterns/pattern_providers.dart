/// Providers of Chat's speech-pattern notes (phase 5).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/contracts/phoneme_recognizer.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/providers.dart';
import '../../../engine/chat/analysis/pattern_validation.dart';
import '../../../engine/chat/llm/device_gate.dart' show maySlowBelowMb;
import '../../../engine/chat/patterns/turn_pattern_source.dart';
import '../chat_ui_providers.dart' show deviceRamMbProvider;

/// Whether speech-pattern detection is switched on for everyone
/// ([kSpeechPatternDetectionValidated]). Tests override it to try both values.
final speechPatternDetectionProvider = Provider<bool>(
  (ref) => kSpeechPatternDetectionValidated,
);

/// The tier Chat's pattern analysis may load when no model is loaded: the light one,
/// unless the phone has at least [fullTierMinRamMb] of memory (unknown means light)
/// and Read's rule ([preferredTier]) says full and it is on the phone. Beside the
/// speech model and the 1.1 GB language model, the 355 MB full model would not fit
/// on a 4 GB phone. Never asks `recommendedTier()` (it may run a benchmark).
Future<ModelTier> patternTier({
  required PhonemeRecognizer recognizer,
  required UserProfile profile,
  required int? ramMb,
}) async {
  if (ramMb == null || ramMb < fullTierMinRamMb) return ModelTier.light;
  final wanted = await preferredTier(recognizer, profile);
  if (wanted == ModelTier.full &&
      await recognizer.isTierAvailable(ModelTier.full)) {
    return ModelTier.full;
  }
  return ModelTier.light;
}

/// Memory, in MiB, from which pattern analysis may use the full phoneme model.
const int fullTierMinRamMb = maySlowBelowMb;

/// Finds the sounds in an answer's recording, on the app's phoneme model. With no
/// model loaded the tier comes from [patternTier].
final turnPatternSourceProvider = Provider<TurnPatternSource>((ref) {
  final recognizer = ref.watch(phonemeRecognizerProvider);
  return PhonemeEventSource(
    recognizer,
    preferredTier: () async => patternTier(
      recognizer: recognizer,
      profile: await ref.read(progressRepositoryProvider).profile(),
      ramMb: await ref.read(deviceRamMbProvider.future),
    ),
  );
});
