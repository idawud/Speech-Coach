import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/chat/chat_providers.dart';
import '../../../data/chat/chat_records.dart';
import '../../../data/chat/chat_settings.dart';
import '../../../engine/chat/llm/answer_comment.dart';
import '../../../engine/chat/llm/conversation_model.dart';
import '../chat_ui_providers.dart';
import '../session/session_registry.dart';
import 'answer_comment_runner.dart';

/// The saved conversations whose summary is being opened for the first time, straight
/// after the conversation. Only these get the comment on the answers: it is shown
/// once and is not saved, so opening the summary again later shows none.
final freshChatSessionsProvider = Provider<Set<int>>((ref) => <int>{});

/// The optional "AI opinion" on the content of the answers. Shows nothing unless
/// the conversation was held with the model, it was just finished, the setting is on
/// and the model is on the phone; and nothing again if it fails, is too slow, is
/// skipped or writes something that fails the checks.
class AnswerCommentSection extends ConsumerStatefulWidget {
  /// Creates the section for the saved session [sessionId].
  const AnswerCommentSection({
    super.key,
    required this.sessionId,
    required this.topicTitle,
    required this.modelMode,
    required this.turns,
  });

  /// The saved session.
  final int sessionId;

  /// The topic.
  final String topicTitle;

  /// Whether the conversation was held with the model (not the prepared questions).
  final bool modelMode;

  /// The saved transcript: all the comment is made from.
  final List<ChatTurnRecord> turns;

  @override
  ConsumerState<AnswerCommentSection> createState() =>
      _AnswerCommentSectionState();
}

class _AnswerCommentSectionState extends ConsumerState<AnswerCommentSection> {
  AnswerCommentRunner? _runner;
  VoidCallback? _unregister;

  @override
  void initState() {
    super.initState();
    // Taken even when nothing is made: "shown once" means once.
    final fresh = ref.read(freshChatSessionsProvider).remove(widget.sessionId);
    final model = ref.read(conversationModelProvider);
    final answered = widget.turns.any(
      (t) => t.role == ChatRole.user && t.body.trim().isNotEmpty,
    );
    if (!fresh ||
        !widget.modelMode ||
        !answered ||
        model is! CommentsOnAnswers) {
      return;
    }
    final runner = _runner = AnswerCommentRunner(
      model: model,
      topicTitle: widget.topicTitle,
      turns: [
        for (final t in widget.turns) ChatTurn(role: t.role, text: t.body),
      ],
    );
    // Deleting all data stops it too: nothing made from it may stay on screen.
    _unregister = ref.read(chatSessionRegistryProvider).register(() async {
      runner.cancel();
      await runner.closed;
    });
    // After the summary is on screen: it never waits for this.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _runner != runner) return;
      var on = ChatSettings.defaults.contentComment;
      var available = false;
      try {
        on = (await ref.read(chatSettingsProvider.future)).contentComment;
        available = on && await model.isAvailable();
      } on Object catch (e) {
        debugPrint('Chat: the model could not be checked (${e.runtimeType}).');
      }
      if (!mounted || _runner != runner) return;
      if (available) {
        runner.start();
      } else {
        // Switched off or not on the phone: nothing is loaded, nothing shown, and a
        // model a closing conversation left loaded is unloaded.
        runner.decline();
      }
    });
  }

  @override
  void dispose() {
    _unregister?.call();
    _runner?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final runner = _runner;
    if (runner == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: runner,
      builder: (context, _) => switch (runner.phase) {
        AnswerCommentPhase.none ||
        AnswerCommentPhase.idle => const SizedBox.shrink(),
        AnswerCommentPhase.working => _Card(
          child: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Writing a short comment on what you said. It takes up to '
                  '20 seconds.',
                ),
              ),
              TextButton(onPressed: runner.skip, child: const Text('Skip')),
            ],
          ),
        ),
        AnswerCommentPhase.ready => _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, point) in runner.points.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                  child: Text('${i + 1}. $point'),
                ),
              const SizedBox(height: 12),
              Text(
                'Written by the model on this phone from your transcript '
                'alone. It is shown once and is not saved.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      },
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A live region: a screen reader announces the card when it appears and when the
    // two points replace the waiting text.
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 24, bottom: 8),
            child: Semantics(
              header: true,
              child: Row(
                children: [
                  const ExcludeSemantics(child: Icon(Icons.smart_toy_outlined)),
                  const SizedBox(width: 8),
                  Text(answerCommentLabel, style: theme.textTheme.titleMedium),
                ],
              ),
            ),
          ),
          Card(
            child: Padding(padding: const EdgeInsets.all(16), child: child),
          ),
        ],
      ),
    );
  }
}
