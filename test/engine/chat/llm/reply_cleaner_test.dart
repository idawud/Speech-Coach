import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/llm/reply_cleaner.dart';

void main() {
  group('cleanReply', () {
    test('keeps a good reply as it is', () {
      expect(
        cleanReply('Interesting. What is the biggest risk?'),
        'Interesting. What is the biggest risk?',
      );
    });

    test('removes think blocks, also an unfinished one', () {
      expect(
        cleanReply('<think>hmm\nlet me see</think>Right. Why that choice?'),
        'Right. Why that choice?',
      );
      expect(cleanReply('Fine. <think>and then I'), 'Fine.');
      expect(cleanReply('</think>Go on. Why?'), 'Go on. Why?');
    });

    test('removes markdown, list markers, stage directions and emoji', () {
      expect(
        cleanReply('**Good** point 😀 [nods] (smiles) _really_.\n- Why now?'),
        'Good point really. Why now?',
      );
      expect(cleanReply('## Heading\n1. First thing?'), 'Heading First thing?');
      expect(cleanReply('Use `cache` here? ✅'), 'Use cache here?');
    });

    test('removes a speaker label', () {
      expect(
        cleanReply('Board member: Understood. What would you do?'),
        'Understood. What would you do?',
      );
    });

    test('keeps at most three sentences', () {
      expect(cleanReply('One. Two. Three. Four. Five?'), 'One. Two. Three.');
    });

    test('stops after the first question', () {
      expect(
        cleanReply('Noted. Why? And how much would it cost?'),
        'Noted. Why?',
      );
      expect(cleanReply('Really?" And then?'), 'Really?"');
    });

    test('adds the probe when there is no question', () {
      expect(
        cleanReply('Good answer.', probe: 'What is the risk?'),
        'Good answer. What is the risk?',
      );
      expect(
        cleanReply('Good answer?', probe: 'What is the risk?'),
        'Good answer?',
      );
      expect(cleanReply('Good answer.'), 'Good answer.');
      expect(cleanReply('Good answer.', probe: '  '), 'Good answer.');
    });

    test('drops a sentence cut off by the token limit', () {
      expect(
        cleanReply('Good. And then we could', probe: 'Why?'),
        'Good. Why?',
      );
      expect(cleanReply('Good and then', probe: 'Why?'), 'Good and then. Why?');
    });

    test('gives up on nothing, or on a speech or health remark', () {
      expect(cleanReply(''), isNull);
      expect(cleanReply('<think>only thoughts</think>'), isNull);
      expect(cleanReply('😀 [smiles]'), isNull);
      for (final remark in [
        'You have a stammer. Why?',
        'It sounds like a speech disorder.',
        'You are lisping a little.',
        'I would diagnose that as nerves.',
        'You seem to have anxiety disorder.',
        'Your speech impediment is clear.',
        'You suffer from this?',
      ]) {
        expect(cleanReply(remark), isNull, reason: remark);
        expect(mentionsDiagnosis(remark), isTrue, reason: remark);
      }
      expect(
        mentionsDiagnosis('We should discuss the disorderly queue?'),
        isFalse,
      );
    });
  });

  test('sentencesOf splits after . ! ?', () {
    expect(sentencesOf(' A b. C d!  E f? '), ['A b.', 'C d!', 'E f?']);
    expect(sentencesOf('  '), isEmpty);
  });
}
