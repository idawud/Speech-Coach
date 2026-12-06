/// The sounds the phoneme model heard, as a short list with times. Pure Dart.
///
/// This is all that is kept of a turn's audio analysis: symbols and times, never
/// samples or probabilities.
library;

import '../../../core/models/phoneme_posteriors.dart';

/// One sound heard, from the greedy decode.
class PhonemeEvent {
  /// Creates an event covering [startMs] to [endMs] of the recording.
  const PhonemeEvent(this.symbol, this.startMs, this.endMs);

  /// The model's IPA symbol.
  final String symbol;

  /// Start of its first frame.
  final int startMs;

  /// End of its last frame.
  final int endMs;

  /// Time it was heard for.
  int get lengthMs => endMs - startMs;

  @override
  bool operator ==(Object other) =>
      other is PhonemeEvent &&
      other.symbol == symbol &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(symbol, startMs, endMs);

  @override
  String toString() => '$symbol@$startMs-$endMs';
}

/// Frames decoded before [decodePhonemesYielding] lets other work run (10 s).
const int _framesPerSlice = 500;

/// Greedy CTC decode of frames [from] up to [to] of [posteriors]: the likeliest
/// symbol of each frame, equal neighbours joined into one event, blanks and the
/// model's special symbols (`<s>`, `</s>`, `<unk>`) left out. The same symbol
/// either side of a blank is two events.
List<PhonemeEvent> decodePhonemes(
  PhonemePosteriors posteriors, {
  int from = 0,
  int? to,
}) {
  final decoder = _Decoder(posteriors);
  decoder.run(from, to ?? posteriors.frames.length);
  return decoder.finish();
}

/// [decodePhonemes] for the whole recording, handing control back to the event
/// loop every [_framesPerSlice] frames so that the screen keeps drawing.
Future<List<PhonemeEvent>> decodePhonemesYielding(
  PhonemePosteriors posteriors,
) async {
  final decoder = _Decoder(posteriors);
  final total = posteriors.frames.length;
  for (var at = 0; at < total; at += _framesPerSlice) {
    decoder.run(
      at,
      at + _framesPerSlice < total ? at + _framesPerSlice : total,
    );
    if (at + _framesPerSlice < total) await Future<void>.delayed(Duration.zero);
  }
  return decoder.finish();
}

class _Decoder {
  _Decoder(this.posteriors) : _frameMs = posteriors.frameMs;

  final PhonemePosteriors posteriors;
  final int _frameMs;
  final _events = <PhonemeEvent>[];
  int _previous = -1;
  int _runStart = 0;
  int _next = 0;

  bool _isEvent(int index) =>
      index != posteriors.blankIndex &&
      !posteriors.vocab[index].startsWith('<');

  void _close() {
    if (_previous >= 0 && _isEvent(_previous)) {
      _events.add(
        PhonemeEvent(
          posteriors.vocab[_previous],
          _runStart * _frameMs,
          _next * _frameMs,
        ),
      );
    }
  }

  void run(int from, int to) {
    for (var f = from; f < to; f++) {
      final frame = posteriors.frames[f];
      var best = 0;
      for (var i = 1; i < frame.length; i++) {
        if (frame[i] > frame[best]) best = i;
      }
      if (best != _previous) {
        _close();
        _previous = best;
        _runStart = f;
      }
      _next = f + 1;
    }
  }

  List<PhonemeEvent> finish() {
    _close();
    _previous = -1;
    return List.unmodifiable(_events);
  }
}

/// The English vowels of the model's vocabulary (eSpeak IPA, 392 symbols), as the
/// decode writes them. Anything not listed here or in [consonantSymbols] (other
/// languages' sounds, tone digits, `??`, modifiers such as `ʲ`) is ignored: it is no
/// syllable and cannot start or join a repeated sound.
const Set<String> vowelSymbols = {
  'a', 'e', 'i', 'o', 'u', 'ə', 'ɛ', 'ɐ', 'ɪ', 'ʊ', 'ʌ', 'æ', 'ɔ', 'ɑ', 'ɜ', //
  'ɚ', 'ᵻ', 'ɒ', 'iː', 'uː', 'eː', 'oː', 'ɑː', 'ɔː', 'ɜː', 'ɛː', 'aː', 'æː', //
  'ɪː', 'ʊː', 'aɪ', 'eɪ', 'oʊ', 'əʊ', 'aʊ', 'ɔɪ', 'oɪ', 'eə', 'iə', 'ʊə', //
  'əl', 'ɑːɹ', 'ɔːɹ', 'oːɹ', 'ɛɹ', 'ɪɹ', 'ʊɹ', 'aɪɚ', 'aɪə',
};

/// The English consonants of the model's vocabulary.
const Set<String> consonantSymbols = {
  'p', 'b', 't', 'd', 'k', 'ɡ', 'f', 'v', 'θ', 'ð', 's', 'z', 'ʃ', 'ʒ', 'h', //
  'tʃ', 'dʒ', 'ts', 'm', 'n', 'ŋ', 'l', 'ɫ', 'ɹ', 'r', 'j', 'w', 'ɾ', 'ʔ',
};

/// Whether [symbol] is an English vowel (a syllable peak).
bool isVowelSymbol(String symbol) => vowelSymbols.contains(symbol);

/// Whether [symbol] is an English consonant.
bool isConsonantSymbol(String symbol) => consonantSymbols.contains(symbol);

/// Syllables heard: one per vowel event. The same vowel either side of a blank is
/// two events and so two syllables (a drawn-out "uh" can read as two); this errs on
/// the side of more syllables, which makes the per-100-syllable rate lower.
int countSyllables(List<PhonemeEvent> events) =>
    events.where((e) => isVowelSymbol(e.symbol)).length;
