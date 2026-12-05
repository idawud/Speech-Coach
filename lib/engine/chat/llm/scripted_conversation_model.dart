/// The guided partner: prepared questions, no model. Pure Dart.
library;

import 'conversation_model.dart';

/// What the partner says after the last answer.
const String scriptedClosingLine =
    "That's all my questions. Thank you, that was a useful conversation.";

/// The first question about a topic the user typed themselves.
String ownTopicOpener(String title) =>
    "Let's talk about $title. What's the main point you want me to take away?";

/// The questions of a guided conversation, at most [count] and never the same twice:
/// [opener], then [followUps] in order with one of [probes] after every second one,
/// then, when those run out, the remaining probes.
List<String> scriptedQuestions({
  required String opener,
  required List<String> followUps,
  required List<String> probes,
  required int count,
}) {
  final used = <String>{opener, ...followUps};
  final spare = [
    for (final probe in probes)
      if (!used.contains(probe)) probe,
  ];
  var next = 0;
  final questions = <String>[opener];
  for (final (i, followUp) in followUps.indexed) {
    questions.add(followUp);
    if (i.isOdd && next < spare.length) questions.add(spare[next++]);
  }
  questions.addAll(spare.skip(next));
  return questions.take(count).toList();
}

/// [ConversationModel] that asks [questions] in order, then says
/// [scriptedClosingLine]. Which one comes next is read from the history, so it can
/// take over a conversation part-way.
class ScriptedConversationModel implements ConversationModel {
  /// Creates the model.
  ScriptedConversationModel(this.questions);

  /// The questions, in order.
  final List<String> questions;

  @override
  String get id => 'scripted';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> load() async {}

  @override
  Stream<String> reply(ConversationContext ctx) {
    final asked = {
      for (final turn in ctx.history)
        if (turn.role == ChatRole.partner) turn.text,
    };
    final count = ctx.history.where((t) => t.role == ChatRole.partner).length;
    // After a model's own questions, skip any prepared one it already asked.
    final line = questions.skip(count).where((q) => !asked.contains(q));
    return Stream.value(line.isEmpty ? scriptedClosingLine : line.first);
  }

  @override
  Future<void> unload() async {}

  @override
  Future<void> dispose() async {}
}
