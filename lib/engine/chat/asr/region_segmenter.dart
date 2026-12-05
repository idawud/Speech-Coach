/// Cuts a recording into stretches of speech while it is being made, from the voice
/// detector's probabilities. Pure Dart.
library;

import 'dart:math';

import '../../../core/contracts/live_recognition.dart';
import '../../../core/models/segment.dart';

/// Sample rate of every recording.
const int chatSampleRate = 16000;

/// A chunk at or above this probability is speech.
const double regionThreshold = 0.5;

/// Speech needed to open a region.
const Duration regionOpenAfter = Duration(milliseconds: 250);

/// Silence that closes a region.
const Duration regionCloseAfter = Duration(milliseconds: 400);

/// Added around each region.
const Duration regionPad = Duration(milliseconds: 150);

/// Longest region before it is cut.
const Duration regionMaxLength = Duration(seconds: 20);

/// How far back from the limit the cut is looked for.
const Duration regionSplitSearch = Duration(seconds: 2);

/// Finds the regions of one recording. Not reusable.
///
/// A region opens after [regionOpenAfter] of unbroken speech, closes after
/// [regionCloseAfter] without speech and is padded by [regionPad] at both ends. One
/// longer than [regionMaxLength] is cut at the least speech-like chunk of its last
/// [regionSplitSearch]; the two halves meet there without padding, so no audio is
/// recognised twice.
class RegionSegmenter {
  /// Samples received.
  int _samples = 0;

  /// Samples per voice-detector chunk.
  int _chunk = 512;

  /// Probability of every chunk so far.
  final List<double> _probabilities = [];

  /// First chunk of the open region, or null.
  int? _start;

  /// Whether the open region begins where another was cut (so it is not padded).
  bool _continues = false;

  /// Unbroken speech chunks while closed, or unbroken silent chunks while open.
  int _run = 0;

  int _chunks(Duration d) =>
      (d.inMicroseconds * chatSampleRate / (_chunk * 1000000)).ceil();

  Duration _at(int samples) =>
      Duration(microseconds: samples * 1000000 ~/ chatSampleRate);

  /// Adds the next block; returns the regions it completed, in order.
  List<Segment> feed(LiveAudioBlock block) {
    _samples += block.samples.length;
    _chunk = block.speechChunkSamples;
    final done = <Segment>[];
    for (final p in block.speechProbabilities) {
      _add(p, done);
    }
    return done;
  }

  void _add(double p, List<Segment> done) {
    final index = _probabilities.length;
    _probabilities.add(p);
    final speech = p >= regionThreshold;
    final start = _start;
    if (start == null) {
      _run = speech ? _run + 1 : 0;
      if (_run >= _chunks(regionOpenAfter)) {
        _start = index - _run + 1;
        _continues = false;
        _run = 0;
      }
      return;
    }
    _run = speech ? 0 : _run + 1;
    if (_run >= _chunks(regionCloseAfter)) {
      _emit(start, index - _run + 1, done);
      _start = null;
      _run = 0;
    } else if (index + 1 - start >= _chunks(regionMaxLength)) {
      _split(start, index, done);
    }
  }

  void _split(int start, int last, List<Segment> done) {
    var cut = max(start + 1, last + 1 - _chunks(regionSplitSearch));
    for (var i = cut + 1; i <= last; i++) {
      // The latest of equals, so that the first half is as long as it can be.
      if (_probabilities[i] <= _probabilities[cut]) cut = i;
    }
    _emit(start, cut, done, cutAtEnd: true);
    // The rest stays open only if there is speech in it.
    final speaks = _probabilities.skip(cut).any((p) => p >= regionThreshold);
    _start = speaks ? cut : null;
    _continues = speaks;
    _run = 0;
    if (speaks) {
      var silent = 0;
      for (var i = last; i >= cut && _probabilities[i] < regionThreshold; i--) {
        silent++;
      }
      _run = silent;
    }
  }

  void _emit(int from, int to, List<Segment> done, {bool cutAtEnd = false}) {
    var start = _at(from * _chunk) - (_continues ? Duration.zero : regionPad);
    var end = _at(to * _chunk) + (cutAtEnd ? Duration.zero : regionPad);
    if (start < Duration.zero) start = Duration.zero;
    if (end > _at(_samples)) end = _at(_samples);
    if (end > start) done.add(Segment(start: start, end: end));
  }

  /// Ends the recording: returns the region still open, if any.
  List<Segment> flush() {
    final start = _start;
    if (start == null) return const [];
    _start = null;
    final done = <Segment>[];
    final silent = _run;
    _run = 0;
    if (silent > 0) {
      _emit(start, _probabilities.length - silent, done);
    } else {
      // Speech to the very end: keep the samples the detector has not scored yet.
      var from = _at(start * _chunk) - (_continues ? Duration.zero : regionPad);
      if (from < Duration.zero) from = Duration.zero;
      if (_at(_samples) > from) {
        done.add(Segment(start: from, end: _at(_samples)));
      }
    }
    return done;
  }
}

/// [region] cut into pieces no longer than [regionMaxLength], for a clip whose
/// regions did not come from [RegionSegmenter].
List<Segment> limitRegion(Segment region) {
  final pieces = <Segment>[];
  var start = region.start;
  while (region.end - start > regionMaxLength) {
    pieces.add(Segment(start: start, end: start + regionMaxLength));
    start += regionMaxLength;
  }
  if (region.end > start) pieces.add(Segment(start: start, end: region.end));
  return pieces;
}
