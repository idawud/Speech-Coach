// Which phoneme tier Chat's pattern analysis may load.
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/ui/chat/patterns/pattern_providers.dart';

class _NoBenchmark extends FakePhonemeRecognizer {
  _NoBenchmark({super.fullAvailable});
  bool asked = false;

  @override
  Future<ModelTier> recommendedTier() async {
    asked = true;
    return super.recommendedTier();
  }
}

void main() {
  Future<ModelTier> tier(
    _NoBenchmark r,
    int? ram, {
    UserProfile profile = const UserProfile(),
  }) => patternTier(recognizer: r, profile: profile, ramMb: ram);

  test(
    'a 4 GB phone and unknown memory use light even with full on it',
    () async {
      final r = _NoBenchmark(fullAvailable: true);
      expect(await tier(r, 3600), ModelTier.light);
      expect(await tier(r, 5999), ModelTier.light);
      expect(await tier(r, null), ModelTier.light);
      expect(r.asked, isFalse);
    },
  );

  test(
    '6000 MiB or more uses full when Read would and it is on the phone',
    () async {
      final r = _NoBenchmark(fullAvailable: true);
      expect(await tier(r, 6000), ModelTier.full);
      expect(await tier(r, 8000), ModelTier.full);
      expect(r.asked, isFalse);
    },
  );

  test(
    'big phone without the full model, or with light chosen, uses light',
    () async {
      expect(await tier(_NoBenchmark(), 8000), ModelTier.light);
      expect(
        await tier(
          _NoBenchmark(fullAvailable: true),
          8000,
          profile: const UserProfile(tierOverride: ModelTier.light),
        ),
        ModelTier.light,
      );
    },
  );
}
