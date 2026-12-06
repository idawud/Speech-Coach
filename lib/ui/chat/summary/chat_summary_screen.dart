import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart' as launcher;

import '../../../core/models/enums.dart';
import '../../../data/chat/chat_content.dart';
import '../../../data/chat/chat_content_repository.dart';
import '../../../data/chat/chat_providers.dart';
import '../../../data/chat/chat_records.dart';
import '../../../data/chat/chat_settings.dart';
import '../../../engine/chat/analysis/bands.dart';
import '../../../engine/chat/analysis/metrics.dart';
import '../../../engine/chat/analysis/priorities.dart';
import '../../../engine/chat/analysis/speech_patterns.dart';
import '../../../engine/chat/llm/conversation_model.dart';
import '../../shell/state_views.dart';
import '../../theme/theme.dart';
import '../chat_history_list.dart' show chatDate;
import '../chat_routes.dart';
import '../chat_ui_providers.dart';
import '../patterns/pattern_providers.dart';
import '../patterns/speech_pattern_card.dart';
import 'answer_comment_section.dart';
import '../patterns/turn_pattern_marks.dart';
import 'transcript_marks.dart';

/// Opens a resource's web page. Only ever called from a tap.
final chatLinkOpenerProvider = Provider<Future<bool> Function(Uri url)>(
  (ref) =>
      (url) => launcher.launchUrl(
        url,
        mode: launcher.LaunchMode.externalApplication,
      ),
);

/// A saved conversation with its turns.
typedef ChatSummary = ({ChatSessionRecord session, List<ChatTurnRecord> turns});

/// The conversation [int], or null when it is not there.
final chatSummaryProvider = FutureProvider.autoDispose
    .family<ChatSummary?, int>((ref, id) async {
      final repo = ref.watch(chatRepositoryProvider);
      final session = await repo.session(id);
      if (session == null) return null;
      return (session: session, turns: await repo.turns(id));
    }, retry: (_, _) => null);

/// Name of a measure.
String metricTitle(MetricId metric) => switch (metric) {
  MetricId.fillers => 'Fillers',
  MetricId.leadWithPoint => 'Leading with the point',
  MetricId.hedges => 'Hedges',
  MetricId.pace => 'Pace',
  MetricId.longPauses => 'Long pauses',
  MetricId.answerLength => 'Answer length',
  MetricId.repetitions => 'Repetitions',
  MetricId.intensifiers => 'Intensifiers',
};

/// A measure's value in words.
String metricText(MetricId metric, double value) => switch (metric) {
  MetricId.fillers ||
  MetricId.hedges ||
  MetricId.repetitions ||
  MetricId.intensifiers => '${value.toStringAsFixed(1)} per 100 words',
  MetricId.leadWithPoint => '${(value * 100).round()}% of answers',
  MetricId.pace => '${value.round()} words per minute',
  MetricId.longPauses => '${value.toStringAsFixed(1)} per minute',
  MetricId.answerLength => '${value.round()} seconds on average',
};

/// A band's label.
String bandLabel(Band band) => switch (band) {
  Band.good => 'Good',
  Band.ok => 'OK',
  Band.workOnIt => 'Work on it',
};

WordStatus _cue(Band band) => switch (band) {
  Band.good => WordStatus.good,
  Band.ok => WordStatus.close,
  Band.workOnIt => WordStatus.fix,
};

SessionMetrics? _metrics(String json) {
  try {
    return SessionMetrics.fromJson(jsonDecode(json) as Map<String, dynamic>);
  } on Object {
    // Unreadable, or saved by another version of the analysis.
    return null;
  }
}

/// What to work on after a conversation, with the figures and the transcript.
class ChatSummaryScreen extends ConsumerWidget {
  /// Creates the screen for the saved session [id].
  const ChatSummaryScreen({super.key, required this.id});

  /// `ChatSessionRecord.id`.
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(chatSummaryProvider(id));
    final content = ref.watch(chatContentProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Summary')),
      body: SafeArea(
        child: switch ((summary, content)) {
          (AsyncData(value: null), _) => MessageView(
            icon: Icons.search_off,
            title: "This conversation isn't here any more",
            actionLabel: 'Back',
            onAction: () => _done(context),
          ),
          (AsyncData(:final value?), AsyncData(value: final tips)) =>
            _SummaryBody(summary: value, content: tips),
          (AsyncValue(error: != null, isLoading: false), _) ||
          (
            _,
            AsyncValue(error: != null, isLoading: false),
          ) => MessageView.error(
            title: "The summary couldn't be opened",
            onRetry: () {
              ref
                ..invalidate(chatSummaryProvider(id))
                ..invalidate(chatContentProvider);
            },
          ),
          _ => const LoadingView(),
        },
      ),
    );
  }
}

void _done(BuildContext context) =>
    context.canPop() ? context.pop() : context.go(chatPath);

class _SummaryBody extends ConsumerWidget {
  const _SummaryBody({required this.summary, required this.content});

  final ChatSummary summary;
  final ChatContent content;

  /// Starts the same topic again; the chat home explains what is missing if it
  /// cannot start.
  Future<void> _again(BuildContext context, WidgetRef ref) async {
    final session = summary.session;
    final router = GoRouter.of(context);
    final ready =
        await ref.read(speechTranscriberProvider).isAvailable() &&
        await ref.read(chatAudioRecorderProvider).checkPermission() ==
            MicPermission.granted;
    if (!context.mounted) return;
    if (!ready) {
      router.go(chatPath);
      return;
    }
    final settings =
        ref.read(chatSettingsProvider).value ?? ChatSettings.defaults;
    final partner =
        session.mode == ChatMode.llm &&
        (ref.read(partnerAvailableProvider).value ?? false);
    router
        .pushReplacement(
          chatSessionPath,
          extra: ChatSessionArgs(
            topicId: session.topicId,
            topicTitle: session.topicTitle,
            topicBrief: content.topic(session.topicId)?.brief,
            persona: session.persona,
            questions: settings.questions,
            mode: partner ? ChatMode.llm : ChatMode.scripted,
          ),
        )
        .ignore();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final session = summary.session;
    final metrics = _metrics(session.metricsJson);
    final measured = metrics != null && metrics.words > 0;
    Widget header(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleMedium),
      ),
    );
    final top = measured ? priorities(metrics) : const <Priority>[];
    // Only with detection validated, the switch on, and findings that say so.
    final flags = decodeFlags(session.flagsJson);
    final notes = speechNotesOn(
      validated: ref.watch(speechPatternDetectionProvider),
      settings: ref.watch(chatSettingsProvider).value ?? ChatSettings.defaults,
    );
    final patternRate = notes && (flags?.shown ?? false)
        ? (flags!.soundRepetitionsPer100Syll ?? 0).round()
        : null;
    final children = <Widget>[
      Text(session.topicTitle, style: theme.textTheme.headlineSmall),
      Text(chatDate(session.startedAt), style: theme.textTheme.bodyMedium),
      header('What to work on'),
      if (!measured)
        const Text('There are no figures for this conversation.')
      else if (top.isEmpty)
        const Text('Nothing stands out this time. Keep practising.'),
      for (final priority in top)
        if (content.tip(priority.tipId) case final tip?)
          _PriorityCard(tip: tip, resources: content.resourcesFor(tip)),
      // Above the figures, so it is found without scrolling past them.
      AnswerCommentSection(
        key: const ValueKey('answer-comment'),
        sessionId: session.id ?? -1,
        topicTitle: session.topicTitle,
        modelMode: session.mode == ChatMode.llm,
        turns: summary.turns,
      ),
      if (measured) ...[
        header('Figures'),
        for (final metric in MetricId.values)
          _MetricCard(metric: metric, value: metricValue(metric, metrics)),
        Text(
          'The bands are rules of thumb, not a judgement of your speaking.',
          style: theme.textTheme.bodySmall,
        ),
      ],
      if (patternRate != null) ...[
        header('Speech patterns'),
        SpeechPatternCard(per100: patternRate),
      ],
      header('Transcript'),
      const _Legend(),
      // Per-answer sound notes: only with detection validated, the switch on and
      // findings saved for this conversation.
      if (notes &&
          flags != null &&
          summary.turns.any(
            (t) => t.role == ChatRole.user && hasTurnMarks(t.metricsJson),
          ))
        Text(turnPatternMarksNote, style: theme.textTheme.bodySmall),
      for (final turn in summary.turns)
        _TurnText(turn: turn, soundNotes: notes && flags != null),
      const SizedBox(height: 16),
      Text(
        'Counts come from automatic transcription on your phone and can be '
        'wrong.',
        style: theme.textTheme.bodySmall,
      ),
      const SizedBox(height: 24),
      FilledButton.icon(
        onPressed: () => _again(context, ref),
        icon: const Icon(Icons.replay),
        label: const Text('Practise this topic again'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: () => _done(context),
        child: const Text('Done'),
      ),
    ];
    return SingleChildScrollView(
      child: ReadingWidth(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _PriorityCard extends ConsumerWidget {
  const _PriorityCard({required this.tip, required this.resources});

  final ChatTip tip;
  final List<ChatResource> resources;

  Future<void> _open(BuildContext context, WidgetRef ref, Uri url) async {
    final messenger = ScaffoldMessenger.of(context);
    var opened = false;
    try {
      opened = await ref.read(chatLinkOpenerProvider)(url);
    } on Exception catch (e) {
      debugPrint('Chat: could not open a link ($e).');
    }
    if (!opened) {
      messenger.showSnackBar(
        SnackBar(content: Text("Couldn't open the link: $url")),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tip.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(tip.how),
            const SizedBox(height: 8),
            Text('Try this: ${tip.drill}'),
            for (final resource in resources) ...[
              const SizedBox(height: 12),
              Text(resource.title, style: theme.textTheme.titleSmall),
              Text(resource.description, style: theme.textTheme.bodySmall),
              if (resource.url case final url?)
                TextButton.icon(
                  onPressed: () => _open(context, ref, url),
                  icon: const Icon(Icons.open_in_new),
                  label: Text('Open ${url.host}'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.metric, required this.value});

  final MetricId metric;
  final double? value;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final band = value == null ? null : bandFor(metric, value);
    return Card(
      child: ListTile(
        title: Text(metricTitle(metric)),
        subtitle: Text(
          value == null ? 'Not measured' : metricText(metric, value),
        ),
        trailing: band == null
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The label beside it says the same, so no second reading.
                  ExcludeSemantics(child: ScoreIcon(_cue(band))),
                  const SizedBox(width: 6),
                  Text(
                    bandLabel(band),
                    style: TextStyle(
                      color: ScoreColors.of(context).forStatus(_cue(band)),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// The underline of each mark: the line's shape tells them apart, not colour.
TextStyle markStyle(TranscriptMark mark) => TextStyle(
  decoration: TextDecoration.underline,
  decorationThickness: 2,
  decorationStyle: switch (mark) {
    TranscriptMark.filler => TextDecorationStyle.solid,
    TranscriptMark.repetition => TextDecorationStyle.wavy,
    TranscriptMark.hedge => TextDecorationStyle.dotted,
  },
);

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 4,
    children: [
      for (final (mark, label) in const [
        (TranscriptMark.filler, 'Filler (solid line)'),
        (TranscriptMark.repetition, 'Repetition (wavy line)'),
        (TranscriptMark.hedge, 'Hedge (dotted line)'),
      ])
        Text(label, style: markStyle(mark)),
    ],
  );
}

class _TurnText extends StatelessWidget {
  const _TurnText({required this.turn, required this.soundNotes});

  final ChatTurnRecord turn;
  final bool soundNotes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = turn.role == ChatRole.user;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(mine ? 'You' : 'Partner', style: theme.textTheme.labelLarge),
          if (mine)
            Text.rich(
              TextSpan(
                children: [
                  for (final piece in markTranscript(turn.body))
                    TextSpan(
                      text: piece.text,
                      style: piece.mark == null ? null : markStyle(piece.mark!),
                    ),
                ],
              ),
              style: theme.textTheme.bodyLarge,
            )
          else
            Text(turn.body, style: theme.textTheme.bodyMedium),
          if (mine && soundNotes)
            TurnPatternMarks(metricsJson: turn.metricsJson),
        ],
      ),
    );
  }
}
