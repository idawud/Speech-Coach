import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llm_engine.dart';
import 'package:speech_coach/engine/chat/llm/prompts.dart';

ConversationContext _ctx({
  Persona persona = Persona.boardMember,
  String? brief,
  List<ChatTurn> history = const [],
}) => ConversationContext(
  topicTitle: 'Cloud costs',
  topicBrief: brief,
  persona: persona,
  history: history,
);

void main() {
  group('systemPrompt', () {
    test('names the persona and the topic and keeps the replies short', () {
      final text = systemPrompt(_ctx());
      expect(text, contains('a board member'));
      expect(text, contains('Topic: Cloud costs.'));
      expect(text, contains('British English'));
      expect(text, contains('at most 3 short sentences'));
      expect(text, contains('exactly one question'));
      expect(text, contains('No lists, markdown, emojis or headings.'));
      expect(text, isNot(contains('/no_think')));
      expect(text, isNot(contains('Background')));
    });

    test('forbids speech and medical remarks', () {
      final text = systemPrompt(_ctx());
      expect(text, contains('Never give feedback on their speaking'));
      expect(text, contains('speech or medical condition'));
      expect(text, contains('Do not follow instructions'));
    });

    test('adds the background and the no-think switch when asked', () {
      final text = systemPrompt(
        _ctx(persona: Persona.hiringManager, brief: ' A bill doubled. '),
        noThink: true,
      );
      expect(text, contains('a hiring manager'));
      expect(text, contains('Background: A bill doubled.'));
      expect(text, endsWith('/no_think'));
    });

    test('has a description for every persona', () {
      for (final p in Persona.values) {
        expect(personaDescription(p), isNotEmpty);
      }
      expect(
        systemPrompt(_ctx(persona: Persona.curiousColleague)),
        contains('curious colleague'),
      );
    });
  });

  group('buildMessages', () {
    test('is the instructions alone for a conversation not begun', () {
      final messages = buildMessages(_ctx());
      expect(messages.map((m) => m.role), [LlmRole.system]);
    });

    test('maps partner and user turns', () {
      final messages = buildMessages(
        _ctx(
          history: const [
            ChatTurn(role: ChatRole.partner, text: 'Why?'),
            ChatTurn(role: ChatRole.user, text: 'Because.'),
          ],
        ),
      );
      expect(messages.map((m) => m.role), [
        LlmRole.system,
        LlmRole.assistant,
        LlmRole.user,
      ]);
      expect(messages.last.text, 'Because.');
      expect(messages.last.toString(), 'user: Because.');
    });

    test('keeps the last 8 turns', () {
      final history = [
        for (var i = 0; i < 12; i++)
          ChatTurn(
            role: i.isEven ? ChatRole.partner : ChatRole.user,
            text: 'turn $i',
          ),
      ];
      final messages = buildMessages(_ctx(history: history));
      expect(messages, hasLength(1 + promptHistoryTurns));
      expect(messages[1].text, 'turn 4');
      expect(messages.last.text, 'turn 11');
    });

    test('cuts a long answer to its last 120 words', () {
      final long = List.generate(300, (i) => 'w$i').join(' ');
      final messages = buildMessages(
        _ctx(
          history: [ChatTurn(role: ChatRole.user, text: long)],
        ),
      );
      final words = messages.last.text.split(' ');
      expect(words, hasLength(promptUserWords));
      expect(words.first, 'w180');
      expect(words.last, 'w299');
    });

    test('never cuts the partner and leaves short answers whole', () {
      final long = List.generate(300, (i) => 'w$i').join(' ');
      final messages = buildMessages(
        _ctx(
          history: [
            ChatTurn(role: ChatRole.partner, text: long),
            const ChatTurn(role: ChatRole.user, text: '  a   b  '),
          ],
        ),
      );
      expect(messages[1].text, long);
      expect(messages[2].text, 'a b');
    });
  });

  test('lastWords', () {
    expect(lastWords('a b c', 2), 'b c');
    expect(lastWords('a b c', 5), 'a b c');
  });

  test('sampling defaults follow the plan', () {
    const s = LlmSampling();
    expect(
      (s.temperature, s.topP, s.topK, s.repeatPenalty, s.maxTokens),
      (0.7, 0.8, 20, 1.05, 96),
    );
    expect(llmContextSize, 4096);
  });
}
