import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/chat/chat_providers.dart';
import '../../data/chat/chat_settings.dart';
import '../../engine/chat/models/chat_model_store.dart';
import 'chat_model_card.dart';
import 'patterns/pattern_providers.dart';
import 'patterns/speech_pattern_card.dart';

/// Saves one change to the Chat settings, saying so if it fails, and rereads
/// them.
Future<void> saveChatSettings(
  BuildContext context,
  WidgetRef ref,
  ChatSettings Function(ChatSettings s) change,
) async {
  final repo = ref.read(chatSettingsRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await repo.update(change);
  } on Exception catch (e) {
    debugPrint('Chat: settings not saved ($e).');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("The setting couldn't be saved. Please try again."),
        ),
      );
    }
  }
  container.invalidate(chatSettingsProvider);
}

/// The Chat settings shown on the Settings screen: the two models, when a turn ends
/// by itself, the number of questions and the speech-pattern notes switch.
class ChatSettingsSection extends ConsumerWidget {
  /// Creates the section.
  const ChatSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(chatSettingsProvider).value;
    final settings = saved ?? ChatSettings.defaults;
    final ready = saved != null;
    return Column(
      children: [
        for (final kind in ChatModelKind.values)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: ChatModelCard(kind: kind, allowDelete: true),
          ),
        ListTile(
          leading: const Icon(Icons.timer_outlined),
          title: const Text('Auto-finish after silence'),
          trailing: DropdownButton<int>(
            key: const Key('chat-auto-finish'),
            value: settings.autoFinishMs,
            underline: const SizedBox.shrink(),
            items: [
              for (final ms in autoFinishChoices)
                DropdownMenuItem(
                  value: ms,
                  child: Text(ms == 0 ? 'Off' : '${ms ~/ 1000} s'),
                ),
            ],
            onChanged: ready
                ? (ms) {
                    if (ms != null) {
                      saveChatSettings(
                        context,
                        ref,
                        (s) => s.copyWith(autoFinishMs: ms),
                      );
                    }
                  }
                : null,
          ),
        ),
        ListTile(
          leading: const Icon(Icons.format_list_numbered),
          title: const Text('Questions per conversation'),
          trailing: DropdownButton<int>(
            key: const Key('chat-questions'),
            value: settings.questions,
            underline: const SizedBox.shrink(),
            items: [
              for (final n in questionChoices)
                DropdownMenuItem(value: n, child: Text('$n')),
            ],
            onChanged: ready
                ? (n) {
                    if (n != null) {
                      saveChatSettings(
                        context,
                        ref,
                        (s) => s.copyWith(questions: n),
                      );
                    }
                  }
                : null,
          ),
        ),
        SwitchListTile(
          key: const Key('chat-content-comment'),
          secondary: const Icon(Icons.smart_toy_outlined),
          title: const Text('AI opinion on your answers'),
          subtitle: const Text(
            'Off by default. After a conversation with the conversation model, a '
            'short comment on what you said, from the transcript alone. It is '
            'made on this phone, shown once and not saved, and may be wrong.',
          ),
          value: settings.contentComment,
          onChanged: ready
              ? (v) => saveChatSettings(
                  context,
                  ref,
                  (s) => s.copyWith(contentComment: v),
                )
              : null,
        ),
        // Hidden until the owner has validated the detection (spike S4).
        if (ref.watch(speechPatternDetectionProvider)) ...[
          SwitchListTile(
            key: const Key('chat-fluency-notes'),
            secondary: const Icon(Icons.graphic_eq),
            title: const Text('Speech-pattern notes'),
            subtitle: const Text(
              'A note in a summary when sounds were repeated in several '
              'conversations. Your recordings are not kept.',
            ),
            value: settings.fluencyNotes,
            onChanged: ready
                ? (v) => saveChatSettings(
                    context,
                    ref,
                    (s) => s.copyWith(fluencyNotes: v),
                  )
                : null,
          ),
          const SpeechHelpTile(),
        ],
      ],
    );
  }
}
