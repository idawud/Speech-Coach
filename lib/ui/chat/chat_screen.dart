import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../data/chat/chat_content.dart';
import '../../data/chat/chat_content_repository.dart';
import '../../data/chat/chat_providers.dart';
import '../../data/chat/chat_records.dart';
import '../../data/chat/chat_settings.dart';
import '../../engine/chat/llm/conversation_model.dart';
import '../../engine/chat/models/chat_model_store.dart';
import '../settings/settings_providers.dart' show voiceStatusProvider;
import '../shell/state_views.dart';
import '../theme/theme.dart';
import 'chat_history_list.dart';
import 'chat_model_card.dart';
import 'chat_readiness.dart';
import 'chat_routes.dart';
import 'chat_settings_section.dart';
import 'chat_ui_providers.dart';

/// Name of a partner.
String personaLabel(Persona persona) => switch (persona) {
  Persona.boardMember => 'Board member',
  Persona.hiringManager => 'Hiring manager',
  Persona.curiousColleague => 'Curious colleague',
};

/// What the topic chips can select besides a category id.
const String _surprise = 'surprise', _custom = 'custom';

/// The Chat tab: the models, the topic, the partner, the length, Start and the past
/// conversations.
class ChatScreen extends ConsumerWidget {
  /// Creates the screen.
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Runs once; the screen does not wait for it.
    ref.watch(chatStartupProvider);
    final content = ref.watch(chatContentProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: switch (content) {
        AsyncData(:final value) => _ChatHome(content: value),
        AsyncValue(error: != null, isLoading: false) => MessageView.error(
          title: "The topics couldn't be opened",
          onRetry: () => ref.invalidate(chatContentProvider),
        ),
        _ => const LoadingView(),
      },
    );
  }
}

class _ChatHome extends ConsumerStatefulWidget {
  const _ChatHome({required this.content});

  final ChatContent content;

  @override
  ConsumerState<_ChatHome> createState() => _ChatHomeState();
}

class _ChatHomeState extends ConsumerState<_ChatHome> {
  String _choice = _surprise;

  /// The topic picked in each category.
  final Map<String, String> _picked = {};

  final _own = TextEditingController();

  /// Set when the microphone was refused on Start.
  MicPermission? _refused;

  bool _starting = false;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  ChatTopic? get _topic {
    final topics = widget.content.topicsIn(_choice);
    if (topics.isEmpty) return null;
    return widget.content.topic(_picked[_choice]) ?? topics.first;
  }

  ChatSessionArgs _args(ChatSettings settings, ChatMode mode) {
    if (_choice == _custom) {
      return ChatSessionArgs(
        topicTitle: _own.text.trim(),
        persona: settings.persona,
        questions: settings.questions,
        mode: mode,
      );
    }
    final all = widget.content.topics;
    final topic = _choice == _surprise
        ? all[ref.read(chatRandomProvider).nextInt(all.length)]
        : _topic!;
    return ChatSessionArgs(
      topicId: topic.id,
      topicTitle: topic.title,
      topicBrief: topic.brief,
      persona: settings.persona,
      questions: settings.questions,
      mode: mode,
    );
  }

  Future<void> _start(ChatSettings settings, ChatMode mode) async {
    // A second tap can arrive before the button is rebuilt as disabled.
    if (_starting) return;
    setState(() => _starting = true);
    try {
      final recorder = ref.read(chatAudioRecorderProvider);
      var permission = await recorder.checkPermission();
      if (permission != MicPermission.granted) {
        permission = await recorder.requestPermission();
      }
      if (!mounted) return;
      final granted = permission == MicPermission.granted;
      setState(() => _refused = granted ? null : permission);
      if (!granted) return;
      context
          .push<void>(chatSessionPath, extra: _args(settings, mode))
          .ignore();
    } on Exception catch (e) {
      debugPrint('Chat: could not start ($e).');
      _say('The conversation could not be started. Please try again.');
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Widget _section(Widget child, {double top = 12}) => ReadingWidth(
    padding: EdgeInsets.fromLTRB(16, top, 16, 0),
    child: SizedBox(width: double.infinity, child: child),
  );

  Widget _header(String title) => _section(
    top: 24,
    Semantics(
      header: true,
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings =
        ref.watch(chatSettingsProvider).value ?? ChatSettings.defaults;
    final store = ref.watch(chatModelStoreProvider);
    final speechState =
        ref.watch(chatModelStatusProvider(ChatModelKind.asr)).value?.state ??
        store.status(ChatModelKind.asr).state;
    final speech = ref.watch(speechAvailableProvider);
    final support = ref.watch(partnerSupportProvider);
    final partner = ref.watch(partnerAvailableProvider).value ?? false;
    final voice = ref.watch(voiceStatusProvider).value;

    return ListenableBuilder(
      listenable: _own,
      builder: (context, _) {
        final ready = readiness(
          // A failed check counts as "not there".
          speechAvailable: speech.hasError ? false : speech.value,
          speechState: speechState,
          canDownload: store.canDownload,
          partnerAvailable: partner,
          support: support,
          topicChosen: _choice != _custom || _own.text.trim().isNotEmpty,
        );
        return ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            if (voice != null && !voice.hasBritishVoice)
              _section(
                _VoiceBanner(
                  onCheck: () => ref.invalidate(voiceStatusProvider),
                ),
              ),
            _section(
              Text(
                'Talk through an engineering topic out loud and see what to '
                'work on. Audio is never kept.',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            _section(const ChatModelCard(kind: ChatModelKind.asr)),
            _section(const ChatModelCard(kind: ChatModelKind.llm)),
            _header('Topic'),
            _section(_topicChips()),
            ..._topicDetail(theme),
            _header('Your partner'),
            _section(
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final p in Persona.values)
                    ChoiceChip(
                      label: Text(personaLabel(p)),
                      selected: settings.persona == p,
                      onSelected: (_) => saveChatSettings(
                        context,
                        ref,
                        (s) => s.copyWith(persona: p),
                      ),
                    ),
                ],
              ),
            ),
            _header('Questions'),
            _section(
              Semantics(
                container: true,
                label: 'Number of questions',
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    for (final n in questionChoices)
                      ButtonSegment(value: n, label: Text('$n')),
                  ],
                  selected: {settings.questions},
                  onSelectionChanged: (v) => saveChatSettings(
                    context,
                    ref,
                    (s) => s.copyWith(questions: v.single),
                  ),
                ),
              ),
            ),
            _section(
              top: 24,
              Text(
                ready.mode == ChatMode.llm
                    ? 'Mode: conversation partner'
                    : 'Mode: guided questions',
                style: theme.textTheme.bodyMedium,
              ),
            ),
            if (_refused case final permission?)
              _section(
                _MicCard(
                  permission: permission,
                  onAllow: () => _start(settings, ready.mode),
                  onSettings: () => ref
                      .read(chatAudioRecorderProvider)
                      .openPermissionSettings(),
                ),
              ),
            _section(
              FilledButton.icon(
                onPressed: ready.canStart && !_starting
                    ? () => _start(settings, ready.mode)
                    : null,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start'),
              ),
            ),
            if (ready.reason case final reason?)
              _section(top: 4, Text(reason, style: theme.textTheme.bodySmall)),
            _header('Past conversations'),
            _section(const ChatHistoryList()),
          ],
        );
      },
    );
  }

  Widget _topicChips() => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final (id, label) in [
        for (final c in widget.content.categories) (c.id, c.title),
        (_surprise, 'Surprise me'),
        (_custom, 'My topic'),
      ])
        ChoiceChip(
          label: Text(label),
          selected: _choice == id,
          onSelected: (_) => setState(() => _choice = id),
        ),
    ],
  );

  List<Widget> _topicDetail(ThemeData theme) {
    if (_choice == _surprise) {
      return [_section(const Text('A topic is picked when you start.'))];
    }
    if (_choice == _custom) {
      return [
        _section(
          TextField(
            controller: _own,
            maxLength: 80,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Your topic',
              hintText: 'For example: moving our builds to a new system',
              border: OutlineInputBorder(),
            ),
          ),
        ),
      ];
    }
    final topic = _topic;
    if (topic == null) return const [];
    return [
      _section(
        Semantics(
          container: true,
          label: 'Chosen topic',
          child: DropdownButton<String>(
            isExpanded: true,
            value: topic.id,
            items: [
              for (final t in widget.content.topicsIn(_choice))
                DropdownMenuItem(
                  value: t.id,
                  child: Text(t.title, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (id) {
              if (id != null) setState(() => _picked[_choice] = id);
            },
          ),
        ),
      ),
      _section(top: 4, Text(topic.brief, style: theme.textTheme.bodyMedium)),
    ];
  }
}

class _VoiceBanner extends StatelessWidget {
  const _VoiceBanner({required this.onCheck});

  final VoidCallback onCheck;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: Icon(
        Icons.warning_amber_outlined,
        color: Theme.of(context).colorScheme.error,
      ),
      title: const Text('No British voice found'),
      subtitle: const Text(
        "Install an English (United Kingdom) voice in your phone's settings to "
        'hear the questions in a British voice.',
      ),
      trailing: IconButton(
        tooltip: 'Check again',
        icon: const Icon(Icons.refresh),
        onPressed: onCheck,
      ),
    ),
  );
}

class _MicCard extends StatelessWidget {
  const _MicCard({
    required this.permission,
    required this.onAllow,
    required this.onSettings,
  });

  final MicPermission permission;
  final VoidCallback onAllow;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final permanent = permission == MicPermission.permanentlyDenied;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              permanent
                  ? 'The microphone is turned off for this app. Turn it on in '
                        "your phone's settings to have a conversation. Audio is "
                        'never kept.'
                  : 'Chat needs the microphone to hear your answers. Audio is '
                        'never kept.',
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: permanent ? onSettings : onAllow,
              icon: Icon(permanent ? Icons.settings_outlined : Icons.mic_none),
              label: Text(permanent ? 'Open settings' : 'Allow microphone'),
            ),
          ],
        ),
      ),
    );
  }
}
