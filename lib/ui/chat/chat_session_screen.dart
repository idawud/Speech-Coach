import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../data/chat/chat_content.dart';
import '../../data/chat/chat_content_repository.dart';
import '../../data/chat/chat_providers.dart';
import '../../data/chat/chat_records.dart';
import '../../data/chat/chat_settings.dart';
import '../../engine/chat/analysis/metrics.dart' show FluencyFlags;
import '../../engine/chat/analysis/speech_patterns.dart';
import '../../engine/chat/device/device_events.dart';
import '../../engine/chat/llm/llama_conversation_model.dart';
import '../../engine/chat/llm/scripted_conversation_model.dart';
import '../shell/state_views.dart';
import 'chat_routes.dart';
import 'chat_ui_providers.dart';
import 'patterns/pattern_providers.dart';
import 'session/chat_session_controller.dart';
import 'session/device_providers.dart';
import 'session/keep_screen_on.dart';
import 'session/pause_card.dart';
import 'session/session_registry.dart';
import 'summary/answer_comment_section.dart';
import 'summary/session_record.dart';

/// Asked instead of a follow-up list when the user typed their own topic.
const List<String> _ownTopicFollowUps = ['What first made this matter to you?'];

/// The conversation, full screen.
class ChatSessionScreen extends ConsumerStatefulWidget {
  /// Creates the screen for [args].
  const ChatSessionScreen({super.key, required this.args});

  /// What was chosen on the chat home.
  final ChatSessionArgs args;

  @override
  ConsumerState<ChatSessionScreen> createState() => _ChatSessionScreenState();
}

class _ChatSessionScreenState extends ConsumerState<ChatSessionScreen> {
  late final AppLifecycleListener _lifecycle;
  ChatSessionController? _controller;

  /// The context of the open confirmation, so it can be closed if the conversation
  /// ends by itself meanwhile.
  BuildContext? _dialog;

  bool _saving = false;
  bool _saveFailed = false;
  Future<void>? _saved;

  /// All the data was deleted while this conversation was open: it is stopped and
  /// nothing from it may be saved.
  bool _wiped = false;

  /// Whether the screen is being kept on (only while a conversation is running).
  bool _awake = true;

  late final VoidCallback _unregister;

  @override
  void initState() {
    super.initState();
    // Hiding the app (home button, screen lock, another app on top) closes the
    // microphone and throws the turn away; coming back pauses nothing more, the
    // user taps Resume. A phone call, other apps' sound and headsets reach the
    // controller through the audio session.
    _lifecycle = AppLifecycleListener(
      onHide: _hidden,
      onPause: _hidden,
      onShow: _shown,
      onResume: _shown,
    );
    _unregister = ref
        .read(chatSessionRegistryProvider)
        .register(_stopForDeletion);
    unawaited(keepScreenOn(true));
  }

  void _hidden() {
    _controller?.handle(DeviceEvent.appHidden);
    _syncAwake();
  }

  void _shown() => _controller?.handle(DeviceEvent.appShown);

  /// The screen stays on only while the conversation is running: not while paused,
  /// failed, saving or closed, and never after the screen is gone.
  void _syncAwake() {
    final phase = _controller?.state.phase;
    final running =
        !_wiped &&
        phase != null &&
        phase != ChatPhase.paused &&
        phase != ChatPhase.error &&
        phase != ChatPhase.finished;
    if (running == _awake) return;
    _awake = running;
    unawaited(keepScreenOn(running));
  }

  /// Delete all data is about to run: stop this conversation, discard its clip and
  /// wait for a save in progress to end (the deletion then removes it).
  Future<void> _stopForDeletion() async {
    _wiped = true;
    _closeDialog();
    final controller = _controller;
    controller?.abandon();
    if (controller != null) await controller.idle;
    await _saved;
    _syncAwake();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _unregister();
    if (_awake) unawaited(keepScreenOn(false));
    _lifecycle.dispose();
    _controller?.removeListener(_changed);
    _controller?.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    final controller = _controller!;
    if (controller.state.phase == ChatPhase.finished) {
      _closeDialog();
      if (controller.answers > 0 && !_saving && !_saveFailed && !_wiped) {
        unawaited(_saved = _save());
      }
    }
    _syncAwake();
    setState(() {});
  }

  /// Measures and saves the conversation, then shows its summary.
  Future<void> _save() async {
    if (_wiped) return;
    final controller = _controller!;
    // Read now: the user may leave during the wait below, and the save must still
    // complete then.
    final repository = ref.read(chatRepositoryProvider);
    final fresh = ref.read(freshChatSessionsProvider);
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      // The last answers' sounds may still be being found (at most 30 s).
      await controller.analysesDone;
      // Everything was deleted meanwhile: nothing may be saved.
      if (_wiped) return;
      // Earlier conversations matter only when this one's sounds were analysed.
      final earlierFlags = controller.turns.any((t) => t.phonemes != null)
          ? [
              for (final s in await repository.sessions())
                ?decodeFlags(s.flagsJson),
            ]
          : const <FluencyFlags>[];
      final (record, turns) = buildSessionRecord(
        topicId: widget.args.topicId,
        topicTitle: widget.args.topicTitle,
        persona: widget.args.persona,
        mode: controller.mode,
        llmModelId: controller.partnerModelId,
        startedAt: controller.startedAt,
        endedAt: controller.endedAt,
        turns: controller.turns,
        earlierFlags: earlierFlags,
      );
      final id = await repository.saveSession(record, turns);
      // Not when the user is already on the way out.
      if (_wiped || !mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) {
        return;
      }
      // The summary may write its one-off comment on this conversation, only if it
      // is opened now: never on a later visit from History.
      fresh.add(id);
      context.pushReplacement(chatSummaryPath(id));
    } on Object catch (e) {
      debugPrint('Chat: saving failed ($e).');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  void _closeDialog() {
    final dialog = _dialog;
    _dialog = null;
    if (dialog != null && dialog.mounted) Navigator.of(dialog).pop(false);
  }

  ChatSessionController _create(ChatContent content, ChatSettings settings) {
    final args = widget.args;
    final topic = content.topic(args.topicId);
    final guided = ScriptedConversationModel(
      scriptedQuestions(
        opener: topic?.opener ?? ownTopicOpener(args.topicTitle),
        followUps: topic?.followUps ?? _ownTopicFollowUps,
        probes: genericProbes,
        count: args.questions,
      ),
    );
    final model = ref.read(conversationModelProvider);
    // A model that can fall back to the prepared questions turn by turn.
    if (args.mode == ChatMode.llm) {
      if (model case final AcceptsGuidedFallback aware) {
        aware.attachGuided(guided);
      }
    }
    final controller = ChatSessionController(
      recorder: ref.read(chatAudioRecorderProvider),
      voice: ref.read(voiceServiceProvider),
      transcriber: ref.read(speechTranscriberProvider),
      partner: args.mode == ChatMode.llm ? model : guided,
      guided: guided,
      mode: args.mode,
      topicTitle: args.topicTitle,
      topicBrief: args.topicBrief,
      persona: args.persona,
      questions: args.questions,
      autoFinishMs: settings.autoFinishMs,
      clock: ref.read(clockProvider),
      audio: ref.read(chatAudioSessionProvider),
      prepare: ref.read(chatClipsProvider).tryClear,
      patterns:
          settings.fluencyNotes && ref.read(speechPatternDetectionProvider)
          ? ref.read(turnPatternSourceProvider)
          : null,
    )..addListener(_changed);
    // Not during the build that made it: starting notifies listeners.
    scheduleMicrotask(() {
      if (mounted) controller.start();
    });
    return controller;
  }

  /// A yes/no question; false when dismissed.
  Future<bool> _confirm({
    required String title,
    required String message,
    required String yes,
  }) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) {
        _dialog = context;
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep going'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(yes),
            ),
          ],
        );
      },
    );
    _dialog = null;
    return answer ?? false;
  }

  Future<void> _askEnd() async {
    final end = await _confirm(
      title: 'End and see your summary?',
      message: "An answer you haven't finished is not included.",
      yes: 'End',
    );
    if (end && mounted && _controller!.state.phase != ChatPhase.finished) {
      await _controller!.end();
    }
  }

  Future<void> _askLeave() async {
    final leave = await _confirm(
      title: 'Leave without a summary?',
      message: 'Nothing from this conversation is saved.',
      yes: 'Leave',
    );
    if (!leave || !mounted) return;
    _controller?.abandon();
    Navigator.of(context).pop();
  }

  /// Whether Back can leave at once: nothing would be lost.
  bool get _nothingToLose {
    final controller = _controller;
    if (controller == null) return true;
    if (_wiped) return true;
    return switch (controller.state.phase) {
      ChatPhase.finished => !_saveFailed,
      ChatPhase.error => controller.answers == 0,
      _ => false,
    };
  }

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(chatContentProvider);
    final settings = ref.watch(chatSettingsProvider);
    if (_controller == null && content.hasValue && !settings.isLoading) {
      _controller = _create(
        content.requireValue,
        settings.value ?? ChatSettings.defaults,
      );
    }
    final controller = _controller;
    final state = controller?.state;
    final canEnd =
        controller != null &&
        controller.answers > 0 &&
        state!.phase != ChatPhase.finished &&
        // A speech recognition failure offers Back only.
        state.error != ChatSessionError.speech;
    return PopScope(
      canPop: _nothingToLose,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.args.topicTitle),
          actions: [
            if (canEnd)
              TextButton(onPressed: _askEnd, child: const Text('End')),
          ],
        ),
        body: SafeArea(
          child: _wiped
              ? MessageView(
                  icon: Icons.delete_outline,
                  title: 'Conversation closed',
                  message:
                      'Your data was deleted, so this conversation was '
                      'stopped. Nothing from it was saved.',
                  actionLabel: 'Back',
                  onAction: () => Navigator.of(context).maybePop(),
                )
              : _saveFailed
              ? MessageView.error(
                  title: "The conversation couldn't be saved",
                  message: 'Check that the phone has free space.',
                  onRetry: _save,
                )
              : controller != null
              ? _SessionBody(
                  controller: controller,
                  questions: widget.args.questions,
                  onWrapUp: _askEnd,
                )
              : content.hasError
              ? MessageView.error(
                  title: "The conversation couldn't be prepared",
                  message: 'Nothing has been recorded.',
                  onRetry: () => ref.invalidate(chatContentProvider),
                )
              : const LoadingView(message: 'Getting ready'),
        ),
      ),
    );
  }
}

class _SessionBody extends StatelessWidget {
  const _SessionBody({
    required this.controller,
    required this.questions,
    required this.onWrapUp,
  });

  final ChatSessionController controller;
  final int questions;
  final VoidCallback onWrapUp;

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    void back() => Navigator.of(context).maybePop();
    return switch (state.phase) {
      ChatPhase.preparing => const LoadingView(message: 'Getting ready'),
      ChatPhase.paused => PauseCard(
        reason: state.pauseReason ?? PauseReason.appHidden,
        canResume: controller.canResume,
        onResume: controller.resume,
      ),
      ChatPhase.error => switch (state.error!) {
        ChatSessionError.partner when state.canUseGuided => MessageView(
          icon: Icons.error_outline,
          title: "The conversation partner didn't answer",
          message: 'You can carry on with prepared questions.',
          actionLabel: 'Use prepared questions',
          onAction: controller.continueGuided,
        ),
        ChatSessionError.speech => MessageView(
          icon: Icons.error_outline,
          title: "Speech recognition isn't working",
          message:
              'Try again later, or delete the speech model in Settings and '
              'download it again.',
          actionLabel: 'Back',
          onAction: back,
        ),
        ChatSessionError.microphone => MessageView(
          icon: Icons.mic_off,
          title: 'The microphone is not allowed',
          message: 'Allow it for Speech Coach in the phone settings.',
          actionLabel: 'Back',
          onAction: back,
        ),
        _ => MessageView(
          icon: Icons.error_outline,
          title: 'Something went wrong',
          message: 'The conversation cannot continue.',
          actionLabel: 'Back',
          onAction: back,
        ),
      },
      ChatPhase.finished when controller.answers > 0 => const LoadingView(
        message: 'Saving your summary',
      ),
      ChatPhase.finished => MessageView(
        icon: Icons.check_circle_outline,
        title: 'Conversation finished',
        message: 'There were no answers to summarise.',
        actionLabel: 'Done',
        onAction: back,
      ),
      ChatPhase.partnerSpeaking ||
      ChatPhase.listening ||
      ChatPhase.transcribing ||
      ChatPhase.thinking => _Conversation(
        controller: controller,
        questions: questions,
        onWrapUp: controller.answers > 0 ? onWrapUp : null,
      ),
    };
  }
}

String _clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';

/// The running conversation: what the partner said above, the turn below.
class _Conversation extends StatelessWidget {
  const _Conversation({
    required this.controller,
    required this.questions,
    this.onWrapUp,
  });

  final ChatSessionController controller;
  final int questions;

  /// Offered once the conversation has gone on a long time.
  final VoidCallback? onWrapUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = controller.state;
    final status = switch (state.phase) {
      ChatPhase.partnerSpeaking => 'Your partner is speaking',
      ChatPhase.listening => 'Listening',
      ChatPhase.transcribing => 'Writing down your answer',
      _ => 'Thinking',
    };
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              if (state.question > 0)
                Text(
                  'Question ${state.question} of $questions',
                  style: theme.textTheme.labelLarge,
                ),
              const SizedBox(height: 8),
              Text(state.caption, style: theme.textTheme.headlineSmall),
              if (state.partial.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('You said', style: theme.textTheme.labelLarge),
                const SizedBox(height: 8),
                Text(state.partial, style: theme.textTheme.bodyLarge),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.wrapUp && onWrapUp != null) ...[
                Semantics(
                  liveRegion: true,
                  child: const Text(
                    "You've been talking for a while. You can end now and "
                    'see your summary.',
                    textAlign: TextAlign.center,
                  ),
                ),
                TextButton(onPressed: onWrapUp, child: const Text('Wrap up')),
                const SizedBox(height: 8),
              ],
              if (state.phase == ChatPhase.listening && state.missed >= 2) ...[
                const Text(
                  'Tip: hold the phone 20 to 30 cm from your mouth.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
              ],
              Semantics(
                liveRegion: true,
                child: Text(
                  status,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              ...switch (state.phase) {
                ChatPhase.partnerSpeaking => [
                  OutlinedButton.icon(
                    onPressed: controller.skip,
                    icon: const Icon(Icons.skip_next),
                    label: const Text('Skip'),
                  ),
                ],
                ChatPhase.listening => [
                  LinearProgressIndicator(
                    value: state.level.clamp(0, 1),
                    minHeight: 8,
                    semanticsLabel: 'Microphone level',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_clock(state.secondsLeft)} left',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: controller.finishAnswer,
                    icon: const Icon(Icons.check),
                    label: const Text("I've finished"),
                  ),
                ],
                _ => [const LinearProgressIndicator()],
              },
            ],
          ),
        ),
      ],
    );
  }
}
