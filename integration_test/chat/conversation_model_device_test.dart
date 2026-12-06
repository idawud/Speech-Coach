// The conversation model on a device: load time, first word, speed, memory and how
// many replies the cleaner accepts (docs/chat-plan.md spike S2). Never the
// microphone, never the network.
//
// DO NOT RUN ON A PHONE WITH AN INSTALLED COPY YOU CARE ABOUT: Flutter reinstalls
// the app for an integration test and may uninstall it afterwards, which deletes its
// data. Use the spike build beside the app (docs/handoff/chat-phase3.md, "S2").
//
//   flutter test integration_test/chat/conversation_model_device_test.dart \
//     --dart-define=CHAT_SIDELOAD=true --dart-define=CHAT_SOAK_MINUTES=15
//
// Skips unless the conversation model is on the device: put the files from
// `python -m tools.models.chat.fetch --llm` into
// `<app external files>/chat-models-v1` (docs/chat-spike.md).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llama_conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llamadart_llm_engine.dart';
import 'package:speech_coach/engine/chat/llm/llm_engine.dart';
import 'package:speech_coach/engine/chat/llm/llm_model_files.dart';
import 'package:speech_coach/engine/chat/llm/prompts.dart';
import 'package:speech_coach/engine/chat/llm/reply_cleaner.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/file_chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/sideload_transport.dart';

const _soakMinutes = int.fromEnvironment('CHAT_SOAK_MINUTES');

/// About 700 tokens of conversation: the size of the prompt S2 asks for.
ConversationContext _context(int variant) {
  const answers = [
    'We moved the batch jobs to spot instances and the bill dropped by about a '
        'third, but twice a week a job gets interrupted and has to restart from '
        'the last checkpoint, which costs us a couple of hours of latency.',
    'I would recommend we keep the monolith for now. The team is six people, the '
        'deployment pipeline is simple, and splitting it would cost us a quarter '
        'of delivery time that we do not have before the audit in March.',
    'The main risk is the vendor lock-in. If their pricing changes, we have no '
        'quick way out, so I would ask for an exit clause and keep a thin '
        'abstraction layer around their API from the start.',
    'For example, last year our recommendation model drifted after a marketing '
        'campaign changed who our users were, and we only noticed when support '
        'tickets went up. Now we monitor the input distribution weekly.',
  ];
  const questions = [
    'What is the one-sentence version of that?',
    'What would you recommend, and why?',
    "What's the biggest risk?",
    'Can you give me a concrete example?',
  ];
  final history = <ChatTurn>[];
  for (var i = 0; i < 4; i++) {
    history
      ..add(
        ChatTurn(role: ChatRole.partner, text: questions[(i + variant) % 4]),
      )
      ..add(
        ChatTurn(role: ChatRole.user, text: answers[(i + variant * 3) % 4]),
      );
  }
  return ConversationContext(
    topicTitle: 'Cloud costs and reliability',
    topicBrief:
        'A cloud bill doubled in a year; the team must decide what to cut.',
    persona: Persona.values[variant % Persona.values.length],
    history: history,
  );
}

/// Peak resident memory of this process in MB (Linux and Android), or null.
int? _peakMb() {
  try {
    final status = File('/proc/self/status').readAsStringSync();
    final kb = RegExp(r'VmHWM:\s+(\d+) kB').firstMatch(status)?.group(1);
    return kb == null ? null : int.parse(kb) ~/ 1024;
  } on Object {
    return null;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('S2: speed, memory and replies of the conversation model', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final store = FileChatModelStore.platform();
      addTearDown(store.dispose);
      if (chatSideloadBuild) await store.download(ChatModelKind.llm);
      final path = await locateLlmModel(store);
      if (path == null) {
        markTestSkipped('the conversation model is not on this device');
        return;
      }

      final engine = LlamadartLlmEngine();
      final loading = Stopwatch()..start();
      await engine.load(path);
      loading.stop();
      // ignore: avoid_print
      print('S2 load: ${loading.elapsedMilliseconds} ms');
      expect(loading.elapsed, lessThanOrEqualTo(const Duration(seconds: 10)));

      var accepted = 0;
      final firstWords = <int>[];
      final speeds = <double>[];

      /// One reply; returns the raw text.
      Future<String> once(int variant) async {
        final messages = buildMessages(_context(variant));
        final raw = StringBuffer();
        final clock = Stopwatch()..start();
        int? first;
        await for (final delta in engine.generate(
          messages,
          const LlmSampling(),
        )) {
          first ??= clock.elapsedMilliseconds;
          raw.write(delta);
        }
        final total = clock.elapsedMilliseconds;
        firstWords.add(first ?? total);
        // About 4 characters a token: the stream arrives in batches of tokens.
        final tokens = raw.length / 4;
        final decoding = (total - (first ?? 0)).clamp(1, total) / 1000;
        if (tokens > 8) speeds.add(tokens / (total / 1000));
        // ignore: avoid_print
        print(
          'S2 reply $variant: first word $first ms, total $total ms, '
          '~${tokens.round()} tokens, decode window ${decoding.toStringAsFixed(1)} s',
        );
        return raw.toString();
      }

      for (var i = 0; i < 20; i++) {
        final raw = await once(i);
        final cleaned = cleanReply(raw);
        // Acceptable on its own: usable text that asks a question.
        if (cleaned != null && cleaned.contains('?')) accepted++;
        // ignore: avoid_print
        print('S2 text $i: ${cleaned ?? '(rejected)'}');
      }

      firstWords.sort();
      speeds.sort();
      final p50 = firstWords[firstWords.length ~/ 2];
      final speed = speeds.isEmpty ? 0.0 : speeds[speeds.length ~/ 2];
      // ignore: avoid_print
      print(
        'S2 summary: accepted $accepted/20, first word p50 $p50 ms, '
        'median ~${speed.toStringAsFixed(1)} tokens/s, peak memory ${_peakMb()} MB',
      );
      expect(
        accepted,
        greaterThanOrEqualTo(17),
        reason: 'replies the cleaner keeps',
      );
      expect(p50, lessThanOrEqualTo(2000), reason: 'first word, ms');
      expect(speed, greaterThanOrEqualTo(10), reason: 'tokens a second');
      final peak = _peakMb();
      if (peak != null) {
        expect(peak, lessThanOrEqualTo(2048), reason: 'peak MB');
      }

      if (_soakMinutes > 0) {
        final until = DateTime.now().add(const Duration(minutes: _soakMinutes));
        final soakSpeeds = <double>[];
        var n = 0;
        while (DateTime.now().isBefore(until)) {
          speeds.clear();
          await once(n++);
          if (speeds.isNotEmpty) soakSpeeds.add(speeds.last);
        }
        soakSpeeds.sort();
        final slowest = soakSpeeds.isEmpty ? 0.0 : soakSpeeds.first;
        // ignore: avoid_print
        print(
          'S2 soak: $n replies in $_soakMinutes min, slowest '
          '~${slowest.toStringAsFixed(1)} tokens/s, peak memory ${_peakMb()} MB',
        );
        expect(
          slowest,
          greaterThanOrEqualTo(6),
          reason: 'soak tokens a second',
        );
      }
      await engine.unload();
    });
  }, timeout: Timeout(Duration(minutes: 30 + _soakMinutes)));

  testWidgets('the model asks its own question, kept to the rules', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final store = FileChatModelStore.platform();
      addTearDown(store.dispose);
      if (chatSideloadBuild) await store.download(ChatModelKind.llm);
      final path = await locateLlmModel(store);
      if (path == null) {
        markTestSkipped('the conversation model is not on this device');
        return;
      }
      final guided = ScriptedConversationModel(const [
        'Opening question?',
        'Prepared second question?',
        'Prepared third question?',
      ]);
      final model = LlamaConversationModel(
        modelId: llmModelId,
        locate: () async => path,
        createEngine: LlamadartLlmEngine.new,
        scripted: guided,
      );
      addTearDown(model.dispose);
      await model.load();
      final reply = await model.reply(_context(0)).join();
      // ignore: avoid_print
      print('S2 model turn: $reply');
      expect(reply, contains('?'));
      expect(
        sentencesOf(reply).length,
        lessThanOrEqualTo(maxReplySentences + 1),
      );
      expect(mentionsDiagnosis(reply), isFalse);
      await model.unload();
    });
  });
}
