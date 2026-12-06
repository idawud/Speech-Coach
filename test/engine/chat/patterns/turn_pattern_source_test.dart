import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';
import 'package:speech_coach/engine/chat/patterns/turn_pattern_source.dart';

const _short = AudioClip(
  path: '/fake/chat_clips/a.wav',
  duration: Duration(seconds: 3),
);

/// No benchmark may run in the middle of a conversation.
class _NoBenchmark extends FakePhonemeRecognizer {
  _NoBenchmark({super.fullAvailable});

  bool asked = false;

  @override
  Future<ModelTier> recommendedTier() async {
    asked = true;
    return super.recommendedTier();
  }
}

/// Samples hold their own index, so a piece shows where in the clip it came from.
class _Audio implements ClipAudio {
  _Audio(this.total);

  final int total;
  final live = <String>{};
  final written = <String, Float32List>{};
  int deletes = 0;

  @override
  Future<Float32List> read(String path) async =>
      Float32List.fromList([for (var i = 0; i < total; i++) i.toDouble()]);

  @override
  Future<String> writePiece(String clipPath, int index, Float32List s) async {
    final path = '$clipPath.piece$index.wav';
    live.add(path);
    written[path] = Float32List.fromList(s);
    return path;
  }

  @override
  Future<void> delete(String path) async {
    deletes++;
    live.remove(path);
  }
}

/// A model whose frame at global position g says "b" when g is even, blank when odd.
class _PieceModel extends FakePhonemeRecognizer {
  _PieceModel(this.audio);

  final _Audio audio;
  final lengths = <int>[];
  int failOn = -1;

  @override
  Future<PhonemePosteriors> recognise(AudioClip clip) async {
    final samples = audio.written[clip.path];
    if (samples == null) throw StateError('no such piece');
    lengths.add(samples.length);
    if (lengths.length - 1 == failOn) throw StateError('model failed');
    final n = samples.length < 400 ? 1 : (samples.length - 400) ~/ 320 + 1;
    return PhonemePosteriors(
      vocab: const ['<pad>', 'b'],
      frames: [
        for (var j = 0; j < n; j++)
          Float32List.fromList(
            (samples[j * 320] ~/ 320).isEven ? [-9, 0] : [0, -9],
          ),
      ],
    );
  }
}

AudioClip _clip(int samples) => AudioClip(
  path: '/fake/chat_clips/long.wav',
  duration: Duration(microseconds: samples * 1000000 ~/ 16000),
);

void main() {
  test('pieces on disk are written beside the clip and removed', () async {
    final dir = Directory.systemTemp.createTempSync('chat_pieces_');
    addTearDown(() => dir.deleteSync(recursive: true));
    const audio = FileClipAudio();
    final clip = '${dir.path}/answer.wav';
    final path = await audio.writePiece(
      clip,
      3,
      Float32List.fromList([0, 0.5, -0.5, 0.25]),
    );
    expect(path, '$clip.piece3.wav');
    final back = await audio.read(path);
    expect(back, hasLength(4));
    expect(back[1], closeTo(0.5, 0.001));
    await audio.delete(path);
    expect(File(path).existsSync(), isFalse);
    // Deleting what is not there is fine.
    await audio.delete(path);
    expect(dir.listSync(), isEmpty);
  });

  test('hears the sounds of the clip with the model already loaded', () async {
    final recognizer = FakePhonemeRecognizer(fullAvailable: true);
    await recognizer.load(ModelTier.full);
    final events = await PhonemeEventSource(recognizer).eventsFor(_short);
    expect(events, isNotNull);
    expect(events, isNotEmpty);
    expect(events!.every((e) => e.endMs > e.startMs), isTrue);
    expect(recognizer.recogniseCount, 1);
    // Read's loaded model is not replaced.
    expect(recognizer.loadedTier, ModelTier.full);
  });

  test('loads the light tier and never asks for the advised one', () async {
    final recognizer = _NoBenchmark(fullAvailable: true);
    await PhonemeEventSource(recognizer).eventsFor(_short);
    expect(recognizer.loadedTier, ModelTier.light);
    expect(recognizer.asked, isFalse);
  });

  group('tier when nothing is loaded', () {
    test('uses the preferred full tier when it is on the phone', () async {
      final recognizer = _NoBenchmark(fullAvailable: true);
      await PhonemeEventSource(
        recognizer,
        preferredTier: () async => ModelTier.full,
      ).eventsFor(_short);
      expect(recognizer.loadedTier, ModelTier.full);
      expect(recognizer.asked, isFalse, reason: 'no benchmark');
    });

    test(
      'falls back to light when the full model is not on the phone',
      () async {
        final recognizer = _NoBenchmark();
        await PhonemeEventSource(
          recognizer,
          preferredTier: () async => ModelTier.full,
        ).eventsFor(_short);
        expect(recognizer.loadedTier, ModelTier.light);
      },
    );

    test('falls back to light when the choice fails', () async {
      final recognizer = _NoBenchmark(fullAvailable: true);
      final events = await PhonemeEventSource(
        recognizer,
        preferredTier: () async => throw StateError('no profile'),
      ).eventsFor(_short);
      expect(events, isNotNull);
      expect(recognizer.loadedTier, ModelTier.light);
    });

    test('a loaded tier is kept, so only one is ever loaded', () async {
      final recognizer = _NoBenchmark(fullAvailable: true);
      await recognizer.load(ModelTier.light);
      await PhonemeEventSource(
        recognizer,
        preferredTier: () async => ModelTier.full,
      ).eventsFor(_short);
      expect(recognizer.loadedTier, ModelTier.light);
    });
  });

  test('a failure is no result, not an error', () async {
    final source = PhonemeEventSource(_Failing());
    expect(await source.eventsFor(_short), isNull);
  });

  test('a cancelled analysis gives nothing', () async {
    final recognizer = FakePhonemeRecognizer();
    final source = PhonemeEventSource(recognizer);
    expect(await source.eventsFor(_short, isCancelled: () => true), isNull);
    expect(recognizer.recogniseCount, 0);
  });

  group('long answers', () {
    // 100 s: 7 pieces of 15 s.
    const total = 100 * 16000;

    test('are run in pieces and joined as one recording', () async {
      final audio = _Audio(total);
      final model = _PieceModel(audio);
      final events = await PhonemeEventSource(
        model,
        audio: audio,
      ).eventsFor(_clip(total));

      // 7 pieces, none longer than 15 s plus a second each side.
      expect(model.lengths, hasLength(7));
      expect(model.lengths.every((n) => n <= 17 * 16000), isTrue);
      // The pieces are gone, every one.
      expect(audio.live, isEmpty);
      expect(audio.deletes, 7);
      // The joined result is the single-pass one: a "b" at every even frame of
      // the whole clip, with no gap or repeat at the cuts.
      final frames = (total - 400) ~/ 320 + 1;
      expect(events, hasLength((frames / 2).ceil()));
      for (var i = 0; i < events!.length; i++) {
        expect(events[i], PhonemeEvent('b', i * 40, i * 40 + 20));
      }
    });

    test('a repeated sound across a cut is still seen', () async {
      final audio = _Audio(total);
      final events = await PhonemeEventSource(
        _PieceModel(audio),
        audio: audio,
      ).eventsFor(_clip(total));
      // The cut at 15 s is frame 750: events either side are 40 ms apart.
      final around = events!.where(
        (e) => e.startMs > 14800 && e.startMs < 15200,
      );
      expect(around.length, greaterThan(5));
      for (var i = 1; i < around.length; i++) {
        expect(
          around.elementAt(i).startMs - around.elementAt(i - 1).startMs,
          40,
        );
      }
    });

    test('a failing piece is no result and its file is gone', () async {
      final audio = _Audio(total);
      final model = _PieceModel(audio)..failOn = 2;
      final events = await PhonemeEventSource(
        model,
        audio: audio,
      ).eventsFor(_clip(total));
      expect(events, isNull);
      expect(audio.live, isEmpty);
      expect(audio.deletes, 3);
    });

    test(
      'cancelling stops between pieces and leaves no piece behind',
      () async {
        final audio = _Audio(total);
        final model = _PieceModel(audio);
        var cancel = false;
        final events = await PhonemeEventSource(model, audio: audio).eventsFor(
          _clip(total),
          isCancelled: () {
            if (model.lengths.length == 2) cancel = true;
            return cancel;
          },
        );
        expect(events, isNull);
        expect(model.lengths, hasLength(2));
        expect(audio.live, isEmpty);
      },
    );

    test('an answer just over the limit is cut, one under is not', () async {
      final whole = FakePhonemeRecognizer();
      await PhonemeEventSource(
        whole,
        audio: _Audio(18 * 16000),
      ).eventsFor(_clip(18 * 16000));
      expect(whole.recogniseCount, 1);

      final audio = _Audio(19 * 16000);
      final model = _PieceModel(audio);
      await PhonemeEventSource(
        model,
        audio: audio,
      ).eventsFor(_clip(19 * 16000));
      expect(model.lengths, hasLength(2));
    });
  });
}

class _Failing extends FakePhonemeRecognizer {
  @override
  Future<PhonemePosteriors> recognise(AudioClip clip) =>
      Future.error(StateError('model failed'));
}
