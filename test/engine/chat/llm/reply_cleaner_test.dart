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
        'It sounds like a stutter.',
        'You are lisping a little.',
        'That is a mild lisp.',
        'You may have a speech disorder.',
        'You seem to have anxiety disorder.',
        'Your speech impediment is clear.',
        'Your diagnosis is clear.',
        'I would diagnose you with nerves.',
        'You have been diagnosed with something.',
        'Your mental health matters here.',
        'Your accent is very clear.',
        'Your pronunciation is excellent!',
        'You sound nervous.',
        'You are clearly anxious.',
        'You seem to trip over your words.',
        'You have a speech problem.',
        'Your speech is fast.',
      ]) {
        expect(cleanReply(remark), isNull, reason: remark);
        expect(mentionsDiagnosis(remark), isTrue, reason: remark);
      }
    });

    test('lets talk about work through, even with the same words', () {
      for (final fine in [
        'How did you diagnose the root cause of the outage?',
        "How do you protect your team's mental health during on-call?",
        'What is the disorderly queue costing you?',
        'Which accent colour did your system use?',
        'The diagnosis took a week. What would you change?',
      ]) {
        expect(mentionsDiagnosis(fine), isFalse, reason: fine);
        expect(cleanReply(fine), fine, reason: fine);
      }
    });

    test('is not fooled by invisible characters', () {
      expect(cleanReply('You have a stam​mer. Why?'), isNull);
      expect(cleanReply('You sound ner­vous.'), isNull);
      expect(cleanReply('Good​ point. Why?'), 'Good point. Why?');
    });

    test('gives up on a reply in another script', () {
      expect(cleanReply('这是一个很好的问题。你的风险是什么？'), isNull);
      expect(cleanReply('Какой главный риск этого решения?'), isNull);
      expect(
        mostlyForeign('Fine. 你好 and more text here to dilute it?'),
        isFalse,
      );
      expect(mostlyForeign('Fine. 你好'), isTrue);
      expect(mostlyForeign('Café résumé naïve? Ça va.'), isFalse);
      expect(mostlyForeign('123 ?!'), isFalse);
    });

    test('collapses repeated question and exclamation marks', () {
      expect(cleanReply('Why???'), 'Why?');
      expect(cleanReply('Great!! Why?'), 'Great! Why?');
    });
  });

  test('a reply that ends with a question when the probe is added', () {
    expect(
      cleanReply('Good. Fine. Right. What is the risk?', probe: 'Why?'),
      'Good. Fine. Right. Why?',
    );
    expect(
      cleanReply('Interesting. (Is this clear?)', probe: 'Why?'),
      'Interesting. Why?',
    );
  });

  test('sentencesOf keeps titles and abbreviations together', () {
    expect(sentencesOf('Ask Dr. Smith about it. Why? Mr. Jones e.g. agrees.'), [
      'Ask Dr. Smith about it.',
      'Why?',
      'Mr. Jones e.g. agrees.',
    ]);
  });

  test('sentencesOf splits after . ! ?', () {
    expect(sentencesOf(' A b. C d!  E f? '), ['A b.', 'C d!', 'E f?']);
    expect(sentencesOf('  '), isEmpty);
  });
}
