// Table tests for the word rules of docs/chat-plan.md.
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/analysis/lexicons.dart';
import 'package:speech_coach/engine/chat/analysis/tokens.dart';
import 'package:speech_coach/engine/chat/asr/speech_transcriber.dart';
import 'package:speech_coach/core/models/segment.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';

/// The matched words, as text.
List<String> _matches(PhraseList list, String text) {
  final tokens = tokenize(text);
  return [
    for (final s in list.find(tokens)) tokens.sublist(s.start, s.end).join(' '),
  ];
}

List<String> _repeats(String text) {
  final tokens = tokenize(text);
  return [
    for (final s in findRepetitions(tokens))
      tokens.sublist(s.start, s.end).join(' '),
  ];
}

void main() {
  group('tokenize', () {
    for (final (text, tokens) in [
      ('', <String>[]),
      ('  ...  ', <String>[]),
      ('Hello, World!', ['hello', 'world']),
      ('I’m not SURE', ["i'm", 'not', 'sure']),
      ("I'd say 90-day", ["i'd", 'say', '90', 'day']),
      ('Well... yes/no', ['well', 'yes', 'no']),
    ]) {
      test('"$text"', () => expect(tokenize(text), tokens));
    }
  });

  test('the vocal fillers are exactly the planned ones', () {
    expect(vocalFillers, {
      'um', 'umm', 'uh', 'uhh', 'er', 'erm', 'ah', 'hmm', 'mm', //
    });
    expect(intensifiers, {'very', 'really', 'quite', 'pretty'});
  });

  group('lexical fillers', () {
    for (final (text, found) in [
      ('basically it works', ['basically']),
      ('you know I mean literally', ['you know', 'i mean', 'literally']),
      ('actually, actually', ['actually', 'actually']),
      ('I like it, like, a lot', <String>[]),
      ('you knew what I meant', <String>[]),
    ]) {
      test('"$text"', () => expect(_matches(lexicalFillers, text), found));
    }
  });

  group('hedges: longest first, never overlapping', () {
    for (final (text, found) in [
      ('I think it is maybe fine', ['i think', 'maybe']),
      ('a little bit slow', ['a little bit']),
      ('a bit slow and a little bit odd', ['a bit', 'a little bit']),
      (
        'I feel like it could be sort of ok',
        ['i feel like', 'could be', 'sort of'],
      ),
      ("I'm not sure, I don't know", ["i'm not sure", "i don't know"]),
      ('I would say it might just work', ['i would say', 'might', 'just']),
      ('justice and mighty', <String>[]),
    ]) {
      test('"$text"', () => expect(_matches(hedges, text), found));
    }

    test('a longer phrase wins over an earlier shorter one', () {
      final list = PhraseList(['b c d', 'a b']);
      expect(list.find(tokenize('a b c d')), [const TokenSpan(1, 4)]);
    });
  });

  group('repetitions', () {
    for (final (text, found) in [
      ('the the plan', ['the']),
      ('the the the plan', ['the', 'the']),
      ('I think I think we should', ['i think']),
      ('we need to we need to go', ['we need to']),
      ('I had had enough', <String>[]),
      ('I know that that is true', <String>[]),
      ('a b c d a b c d', <String>[]),
      ('no repeats here at all', <String>[]),
      ('', <String>[]),
      ('so', <String>[]),
    ]) {
      test('"$text"', () => expect(_repeats(text), found));
    }

    test('doubled phrases starting with "had" still count', () {
      expect(_repeats('had to had to'), ['had to']);
    });
  });

  group('point first', () {
    final filler = List.filled(30, 'x').join(' ');
    for (final (text, result) in <(String, bool?)>[
      ('', null),
      ('I recommend we wait', true),
      ('My recommendation is to wait', true),
      ("I'd recommend waiting", true),
      ('The short answer is no', true),
      ('In short, we should stop', true),
      ('Yes, ship it', true),
      ('No', true),
      ('The system is old and slow', false),
      // "well" blocks only as the first word.
      ('Well, we should wait', false),
      ('Well yes', false),
      ('It works well so we should keep it', true),
      ('Yes it works well', true),
      // Blocking openings within the first 8 words.
      ("That's a good question, I recommend waiting", false),
      ("That's a great question and my take is wait", false),
      ('Good question. We should wait', false),
      ('It depends but I believe so', false),
      ('So basically we should wait', false),
      ('To be honest the key is speed', false),
      ('Let me think, the main risk is cost', false),
      // The same words after the opening do not block.
      ('We should wait a while longer now and then it depends', true),
      // The marker must be inside the first 30 words.
      ('$filler we should wait', false),
      ('${List.filled(28, 'x').join(' ')} we should', true),
      ('${List.filled(29, 'x').join(' ')} we should', false),
      // Whole words only.
      ('I recommended nothing', false),
      ('Yesterday was fine', false),
    ]) {
      test('"$text"', () => expect(leadsWithPoint(tokenize(text)), result));
    }
  });

  group('example markers', () {
    for (final (text, found) in [
      ('For example, the cache', true),
      ('for instance', true),
      ('when I led the team', true),
      ('we did it last year', true),
      ('at my previous job', true),
      ('at the office', false),
      ('at my last job', true),
      ('in my last role', true),
      ('an example would help', false),
    ]) {
      test('"$text"', () {
        expect(exampleMarkers.occursIn(tokenize(text)), found);
      });
    }
  });

  test('a transcript joins its regions and tokenises them', () {
    const segment = Segment(start: Duration.zero, end: Duration(seconds: 1));
    const transcript = Transcript([
      TranscribedRegion(region: segment, text: ' We’re ready. '),
      TranscribedRegion(region: segment, text: ''),
      TranscribedRegion(region: segment, text: 'Go'),
    ]);
    expect(transcript.text, 'We’re ready. Go');
    expect(transcript.tokens, ["we're", 'ready', 'go']);
    expect(const Transcript([]).text, '');
  });

  test('spans and model errors describe themselves', () {
    expect(const TokenSpan(1, 3), const TokenSpan(1, 3));
    expect(const TokenSpan(1, 3).hashCode, const TokenSpan(1, 3).hashCode);
    expect('${const TokenSpan(1, 3)}', '[1, 3)');
    expect('${const ChatModelException('no model')}', contains('no model'));
  });
}
