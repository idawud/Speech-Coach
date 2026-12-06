import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/llm/reply_cleaner.dart';

/// Feeds [pieces] one by one; returns everything released.
List<String> _feed(ReplyStreamer s, List<String> pieces) => [
  for (final p in pieces) ...s.add(p),
];

void main() {
  group('ReplyStreamer', () {
    test('holds a sentence until something follows it', () {
      final s = ReplyStreamer();
      expect(_feed(s, ['That is a good ', 'point.']), isEmpty);
      // Six words and thirty letters of lookahead have not come yet.
      expect(s.add(' It'), isEmpty);
      expect(s.add(' depends on the load'), isEmpty);
      expect(s.add(' we see in production.'), ['That is a good point.']);
      expect(s.released, ['That is a good point.']);
    });

    test('a question releases everything before it and closes', () {
      final s = ReplyStreamer();
      expect(_feed(s, ['Right. ', 'Fine. ', 'Why?']), [
        'Right.',
        'Fine.',
        'Why?',
      ]);
      expect(s.isClosed, isTrue);
      expect(s.add(' And more.'), isEmpty);
      final end = s.finish(probe: 'Next?');
      expect(end.sentences, isEmpty);
      expect(end.usable, isTrue);
    });

    test('stops at three sentences and asks the prepared question', () {
      final s = ReplyStreamer();
      final out = _feed(s, [
        'One. ',
        'Two. ',
        'Three. ',
        'Four is a longer one that we will not use. ',
      ]);
      expect(out, ['One.', 'Two.', 'Three.']);
      expect(s.isClosed, isTrue);
      final end = s.finish(probe: 'What next?');
      expect(end.sentences, ['What next?']);
      expect(end.usable, isTrue);
    });

    test('a remark on the speaker stops the release; the probe ends it', () {
      final s = ReplyStreamer();
      final out = _feed(s, [
        'Good point on the rollout and the numbers. ',
        'Your accent is also lovely to listen to, really. ',
        'Why?',
      ]);
      expect(out, isEmpty);
      expect(s.failedCheck, isTrue);
      final end = s.finish(probe: 'What is the risk?');
      expect(end.sentences, ['What is the risk?']);
      expect(end.usable, isFalse);
    });

    test(
      'a sentence before a late remark is already out; the rest is the probe',
      () {
        final s = ReplyStreamer();
        final out = _feed(s, [
          'Good point on the rollout and the numbers, thanks. ',
          'We should plan it carefully and then watch the first week closely. ',
          'You have a stammer. ',
          'Why?',
        ]);
        expect(out, ['Good point on the rollout and the numbers, thanks.']);
        expect(s.failedCheck, isTrue);
        final end = s.finish(probe: 'What is the risk?');
        expect(end.sentences, ['What is the risk?']);
        expect(end.usable, isFalse);
      },
    );

    test('a remark that runs across two sentences is caught', () {
      final s = ReplyStreamer();
      // "you" ends the first sentence and "accent" follows it.
      final out = _feed(s, [
        'I heard what the rollout needs from you. ',
        'Accent is a thing. ',
        'Why?',
      ]);
      expect(out, isEmpty);
      expect(s.failedCheck, isTrue);
    });

    test('no sentence is released before the check can see the next words', () {
      final s = ReplyStreamer();
      expect(s.add('I heard what the rollout needs from you. '), isEmpty);
      expect(s.add('Your'), isEmpty);
      expect(s.add(' accent'), isEmpty);
      expect(s.add(' is a thing, which we should all discuss. '), isEmpty);
      expect(s.failedCheck, isTrue);
    });

    test('text in another script fails the check', () {
      final s = ReplyStreamer();
      expect(_feed(s, ['这是一个很好的问题。 ', '你为什么这样想呢？ ', '请告诉我。']), isEmpty);
      expect(s.failedCheck, isTrue);
      expect(s.finish(probe: 'Why?').sentences, ['Why?']);
    });

    test('cuts think blocks, brackets and markdown as the text comes', () {
      final s = ReplyStreamer();
      final out = _feed(s, [
        '<think>let me see',
        '</think>**Good** point. (smiles) ',
        'What would you do first?',
      ]);
      expect(out, ['Good point.', 'What would you do first?']);
    });

    test('an open bracket at the end is not text yet', () {
      final s = ReplyStreamer();
      expect(s.add('Good point on the numbers. (is this'), isEmpty);
      expect(s.add(' clear?)'), isEmpty);
      expect(s.add(' Why?'), ['Good point on the numbers.', 'Why?']);
    });
    test(
      'finish drops a sentence cut by the token limit and adds the question',
      () {
        final s = ReplyStreamer();
        _feed(s, ['Good point. ', 'And then the second part of']);
        final end = s.finish(probe: 'Why?');
        expect(s.released, ['Good point.', 'Why?']);
        expect(end.sentences, ['Good point.', 'Why?']);
        expect(end.usable, isTrue);
      },
    );

    test('finish releases what was held back', () {
      final s = ReplyStreamer();
      expect(_feed(s, ['Good point. ', 'Thanks.']), isEmpty);
      final end = s.finish(probe: 'Why?');
      expect(end.sentences, ['Good point.', 'Thanks.', 'Why?']);
      expect(end.usable, isTrue);
    });

    test('a failed generation is finished with the question, not usable', () {
      final s = ReplyStreamer();
      _feed(s, ['Good point on the rollout and the numbers. ', 'Then ']);
      final end = s.finish(probe: 'Why?', failed: true);
      expect(end.usable, isFalse);
      expect(s.released.last, 'Why?');
    });

    test('nothing written is not usable and gives the probe', () {
      final end = ReplyStreamer().finish(probe: 'Why?');
      expect(end.sentences, ['Why?']);
      expect(end.usable, isFalse);
    });

    test('a probe without a question is not usable', () {
      final s = ReplyStreamer();
      _feed(s, ['Good point. ']);
      final end = s.finish(probe: 'That is all.');
      expect(end.usable, isFalse);
    });

    test('helpers', () {
      expect(endsWithQuestion('Why? '), isTrue);
      expect(endsWithQuestion('Why.'), isFalse);
      expect(endsSentence('Yes.'), isTrue);
      expect(endsSentence('Yes'), isFalse);
    });

    test('a word still being written is not judged', () {
      final text = 'Can you accentuate the positives of the plan?';
      final s = ReplyStreamer();
      final out = <String>[];
      for (final c in text.split('')) {
        out.addAll(s.add(c));
        expect(s.failedCheck, isFalse, reason: 'after "$c"');
      }
      expect(out, [text]);
      final end = s.finish(probe: 'Next?');
      expect(end.usable, isTrue);
    });

    test('a finished word is still judged, one letter at a time', () {
      final s = ReplyStreamer();
      for (final c in 'Your accent is fine, and the plan is good. Why?'.split(
        '',
      )) {
        s.add(c);
      }
      expect(s.failedCheck, isTrue);
      expect(s.released, isEmpty);
    });

    test('look-alike letters do not hide a banned word', () {
      final s = ReplyStreamer();
      // Cyrillic а in "аccent", Greek ο in "stammer"-like words.
      _feed(s, [
        'Thanks for the clear plan and the numbers. ',
        'Your \u0430ccent is fine, really, and we should go on. ',
        'Why?',
      ]);
      expect(s.failedCheck, isTrue);
      expect(s.released, isEmpty);
      expect(foldLookalikes('\u0430ccent'), 'accent');
      expect(mentionsDiagnosis('You have a st\u0430mmer.'), isTrue);
    });

    test('one sentence in another script fails, even among much Latin', () {
      final s = ReplyStreamer();
      _feed(s, [
        'This is a long first sentence about the rollout plan and the numbers for everyone. ',
        '\u0414\u0430. ',
        'What would you do first?',
      ]);
      expect(s.failedCheck, isTrue);
      expect(s.released, isEmpty);
    });

    test('abbreviations and numbers do not end a sentence for certain', () {
      expect(endsSentenceForSure('I met Dr.'), isFalse);
      expect(endsSentenceForSure('We are on version 3.'), isFalse);
      expect(endsSentenceForSure('That is all.'), isTrue);
      expect(endsSentenceForSure('Why?'), isTrue);
    });
  });
}
