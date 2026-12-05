import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/contracts/live_recognition.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/engine/chat/asr/region_segmenter.dart';

import 'blocks.dart';

const _pad = Duration(milliseconds: 150);

List<Segment> _run(List<LiveAudioBlock> blocks) {
  final segmenter = RegionSegmenter();
  return [for (final b in blocks) ...segmenter.feed(b), ...segmenter.flush()];
}

Segment _segment(Duration start, Duration end) =>
    Segment(start: start, end: end);

void main() {
  test('opens after 250 ms of speech and closes after 400 ms of silence', () {
    final segmenter = RegionSegmenter();
    expect(segmenter.feed(silence(960)), isEmpty); // 30 chunks
    expect(segmenter.feed(block(20, 0.5)), isEmpty); // at the threshold
    expect(segmenter.feed(block(12, 0.1)), isEmpty); // 384 ms: not yet
    final done = segmenter.feed(block(1, 0.1)); // 416 ms
    expect(done, [_segment(chunkTime(30) - _pad, chunkTime(50) + _pad)]);
    expect(segmenter.flush(), isEmpty);
  });

  test('ignores speech shorter than 250 ms', () {
    // 7 chunks are 224 ms.
    expect(
      _run([block(7, 0.9), block(20, 0.1), block(7, 0.9), block(20, 0.1)]),
      isEmpty,
    );
    // Broken runs do not add up.
    expect(
      _run([block(5, 0.9), block(1, 0.1), block(5, 0.9), block(20, 0.1)]),
      isEmpty,
    );
    expect(_run([block(8, 0.9), block(20, 0.1)]), hasLength(1));
  });

  test('keeps a short silence inside one region', () {
    final regions = _run([
      block(10, 0.9),
      block(12, 0.1),
      block(10, 0.9),
      block(20, 0.1),
    ]);
    expect(regions, [_segment(Duration.zero, chunkTime(32) + _pad)]);
  });

  test('finds several regions, without overlap', () {
    final regions = _run([
      block(10, 0.9),
      block(13, 0.1),
      block(10, 0.9),
      block(13, 0.1),
    ]);
    expect(regions, hasLength(2));
    expect(regions[1].start, greaterThan(regions[0].end));
  });

  test('clamps the padding to the recording', () {
    // Speech from the first sample, still going at the end.
    expect(_run([block(10, 0.9)]), [_segment(Duration.zero, chunkTime(10))]);
    // Ends 2 chunks after the speech: less than the padding.
    expect(_run([block(10, 0.9), block(2, 0.1)]), [
      _segment(Duration.zero, chunkTime(12)),
    ]);
  });

  test('flush pads from the last speech when silence has begun', () {
    expect(_run([block(20, 0.1), block(10, 0.9), block(8, 0.1)]), [
      _segment(chunkTime(20) - _pad, chunkTime(30) + _pad),
    ]);
    final segmenter = RegionSegmenter()..feed(block(10, 0.9));
    expect(segmenter.flush(), hasLength(1));
    expect(segmenter.flush(), isEmpty);
  });

  test('samples the detector has not scored are kept at the end', () {
    final regions = _run([block(20, 0.1), block(10, 0.9), block(0, 0)]);
    expect(regions.single.end, chunkTime(30));
  });

  test('cuts a long region at the quietest chunk of its last 2 s', () {
    // 600 chunks of speech with one dip at chunk 590, in the last 2 s before 20 s
    // (625 chunks), then more speech.
    final segmenter = RegionSegmenter();
    final done = [
      ...segmenter.feed(block(590, 0.9)),
      ...segmenter.feed(block(1, 0.2)),
      ...segmenter.feed(block(100, 0.9)),
    ];
    expect(done, [_segment(Duration.zero, chunkTime(590))]);
    final rest = segmenter.flush().single;
    expect(rest.start, chunkTime(590), reason: 'no padding at the cut');
    expect(rest.end, chunkTime(691));
  });

  test('cuts at the latest chunk when all are alike', () {
    final done = RegionSegmenter().feed(block(700, 0.9));
    expect(done.single.end, chunkTime(624));
    expect(done.single.end, lessThanOrEqualTo(regionMaxLength));
  });

  test('keeps no region after a cut when only silence follows', () {
    final segmenter = RegionSegmenter();
    final done = [
      ...segmenter.feed(block(615, 0.9)),
      ...segmenter.feed(block(10, 0.1)),
    ];
    // The latest silent chunk before the limit is where it is cut.
    expect(done, [_segment(Duration.zero, chunkTime(624))]);
    expect(segmenter.flush(), isEmpty);
  });

  test('silence after a cut still closes the rest', () {
    // The cut at 20 s is at chunk 610 (the latest quietest), with 15 chunks of the
    // rest already seen, 9 of them silent.
    final segmenter = RegionSegmenter();
    final done = [
      ...segmenter.feed(block(610, 0.9)),
      ...segmenter.feed(block(1, 0.05)),
      ...segmenter.feed(block(5, 0.9)),
      ...segmenter.feed(block(9, 0.3)),
      ...segmenter.feed(block(4, 0.3)), // 13 silent in all
    ];
    expect(done, [
      _segment(Duration.zero, chunkTime(610)),
      _segment(chunkTime(610), chunkTime(616) + _pad),
    ]);
    expect(segmenter.flush(), isEmpty);
  });

  test('limitRegion cuts every 20 s', () {
    Duration s(int seconds) => Duration(seconds: seconds);
    expect(limitRegion(_segment(s(0), s(20))), [_segment(s(0), s(20))]);
    expect(limitRegion(_segment(s(1), s(46))), [
      _segment(s(1), s(21)),
      _segment(s(21), s(41)),
      _segment(s(41), s(46)),
    ]);
  });
}
