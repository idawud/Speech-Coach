import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/engine/chat/patterns/turn_pattern_source.dart';

const _clip = AudioClip(
  path: '/fake/chat_clips/a.wav',
  duration: Duration(seconds: 3),
);

void main() {
  test('hears the sounds of the clip with the model already loaded', () async {
    final recognizer = FakePhonemeRecognizer(fullAvailable: true);
    await recognizer.load(ModelTier.full);
    final events = await PhonemeEventSource(recognizer).eventsFor(_clip);
    expect(events, isNotNull);
    expect(events, isNotEmpty);
    expect(events!.every((e) => e.endMs > e.startMs), isTrue);
    expect(recognizer.recogniseCount, 1);
    // Read's loaded model is not replaced.
    expect(recognizer.loadedTier, ModelTier.full);
  });

  test(
    'loads the advised tier when it is on the phone, else the light one',
    () async {
      final advised = FakePhonemeRecognizer(
        recommended: ModelTier.full,
        fullAvailable: true,
      );
      await PhonemeEventSource(advised).eventsFor(_clip);
      expect(advised.loadedTier, ModelTier.full);

      final missing = FakePhonemeRecognizer(recommended: ModelTier.full);
      await PhonemeEventSource(missing).eventsFor(_clip);
      expect(missing.loadedTier, ModelTier.light);
    },
  );

  test('a failure is no result, not an error', () async {
    final source = PhonemeEventSource(_Failing());
    expect(await source.eventsFor(_clip), isNull);
  });
}

class _Failing extends FakePhonemeRecognizer {
  @override
  Future<PhonemePosteriors> recognise(AudioClip clip) =>
      Future.error(StateError('model failed'));
}
