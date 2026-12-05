// The guided partner's question order.
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_content.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';

const _probes = ['p1', 'p2', 'p3', 'p4'];

ConversationContext _context(List<String> asked) => ConversationContext(
  topicTitle: 't',
  persona: Persona.boardMember,
  history: [
    for (final q in asked) ...[
      ChatTurn(role: ChatRole.partner, text: q),
      const ChatTurn(role: ChatRole.user, text: 'answer'),
    ],
  ],
);

void main() {
  test('opener, follow-ups in order, a probe after every second one', () {
    expect(
      scriptedQuestions(
        opener: 'o',
        followUps: ['f1', 'f2', 'f3', 'f4', 'f5'],
        probes: _probes,
        count: 8,
      ),
      ['o', 'f1', 'f2', 'p1', 'f3', 'f4', 'p2', 'f5'],
    );
  });

  test('other probes follow when the follow-ups run out', () {
    expect(
      scriptedQuestions(
        opener: 'o',
        followUps: ['f1', 'p1'],
        probes: _probes,
        count: 8,
      ),
      ['o', 'f1', 'p1', 'p2', 'p3', 'p4'],
    );
    expect(
      scriptedQuestions(opener: 'o', followUps: [], probes: _probes, count: 3),
      ['o', 'p1', 'p2'],
    );
  });

  test('eight different questions even for a topic of the user\'s own', () {
    final questions = scriptedQuestions(
      opener: ownTopicOpener('Rust'),
      followUps: ['One more?'],
      probes: genericProbes,
      count: 8,
    );
    expect(questions, hasLength(8));
    expect(questions.toSet(), hasLength(8));
    expect(questions.first, contains('Rust'));
  });

  test('says the next line from the history, then closes', () async {
    final model = ScriptedConversationModel(['a', 'b']);
    expect(model.id, 'scripted');
    expect(await model.isAvailable(), isTrue);
    await model.load();
    expect(await model.reply(_context([])).join(), 'a');
    expect(await model.reply(_context(['a'])).join(), 'b');
    expect(await model.reply(_context(['a', 'b'])).join(), scriptedClosingLine);
    await model.unload();
    await model.dispose();
  });

  test('does not repeat a question already asked by someone else', () async {
    final model = ScriptedConversationModel(['a', 'b', 'c']);
    expect(await model.reply(_context(['b'])).join(), 'c');
  });
}
