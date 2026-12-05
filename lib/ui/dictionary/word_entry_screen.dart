import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contracts/voice_service.dart';
import '../../core/providers.dart';
import '../../data/dictionary/dictionary.dart';
import '../../data/dictionary/word_of_day_settings.dart';
import '../coach/sounds/coach_speech.dart';
import '../settings/settings_providers.dart';
import '../shell/state_views.dart';
import '../theme/theme.dart';
import 'dictionary_providers.dart';
import 'dictionary_routes.dart';
import 'dictionary_widgets.dart';
import 'part_of_speech.dart';

/// One word: pronunciation, play buttons, definitions and example sentences.
class WordEntryScreen extends ConsumerStatefulWidget {
  /// Creates the screen for [word].
  const WordEntryScreen({super.key, required this.word});

  /// The text looked up.
  final String word;

  @override
  ConsumerState<WordEntryScreen> createState() => _WordEntryScreenState();
}

class _WordEntryScreenState extends ConsumerState<WordEntryScreen> {
  late final CoachSpeech _speech;

  @override
  void initState() {
    super.initState();
    _speech = CoachSpeech(ref.read(voiceServiceProvider));
  }

  @override
  void dispose() {
    _speech.dispose();
    super.dispose();
  }

  Future<void> _openMatch(String word) async {
    await _speech.stop();
    if (!mounted) return;
    context.push<void>(dictionaryWordPath(word)).ignore();
    try {
      await ref.read(dictionarySettingsRepositoryProvider).addRecent(word);
      if (mounted) ref.invalidate(recentWordsProvider);
    } on Exception catch (e) {
      debugPrint('Dictionary: recent word not saved ($e).');
    }
  }

  @override
  Widget build(BuildContext context) {
    final lookup = ref.watch(wordLookupProvider(widget.word));
    return Scaffold(
      appBar: AppBar(title: const Text('Dictionary')),
      body: switch (lookup) {
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            ReadingWidth(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: value.entries.isEmpty
                    ? _notFound(value)
                    : _found(value),
              ),
            ),
          ],
        ),
        AsyncValue(error: != null, isLoading: false) => MessageView.error(
          title: "The dictionary couldn't be opened",
          onRetry: () {
            ref.invalidate(dictionaryProvider);
            ref.invalidate(wordLookupProvider(widget.word));
          },
        ),
        _ => const LoadingView(message: 'Opening the dictionary…'),
      },
    );
  }

  Widget _voiceNote() {
    final status = ref.watch(voiceStatusProvider).value;
    if (status == null || status.hasBritishVoice) {
      return const SizedBox.shrink();
    }
    return const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'No British voice is installed, so another voice is used. You '
              "can add one in your phone's text-to-speech settings.",
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _notFound(WordLookup lookup) => [
    Text(
      "'${lookup.query}' isn't in the offline dictionary.",
      style: Theme.of(context).textTheme.titleMedium,
    ),
    const SizedBox(height: 16),
    Row(
      children: [
        SpeakButton(
          speech: _speech,
          id: 'word',
          text: lookup.query,
          tooltip: 'Play ${lookup.query}',
        ),
        const SizedBox(width: 8),
        const Expanded(child: Text('Hear it anyway')),
      ],
    ),
    _voiceNote(),
    if (lookup.nearMatches.isNotEmpty) ...[
      const SizedBox(height: 16),
      const Text('Did you mean:'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final match in lookup.nearMatches)
            ActionChip(label: Text(match), onPressed: () => _openMatch(match)),
        ],
      ),
    ],
  ];

  List<Widget> _found(WordLookup lookup) {
    final theme = Theme.of(context);
    final entry = lookup.entries.first;
    var example = 0;
    int nextExample() => example++;
    return [
      Semantics(
        header: true,
        child: Text(entry.word, style: theme.textTheme.headlineMedium),
      ),
      ..._ipa(lookup, entry),
      const SizedBox(height: 8),
      Row(
        children: [
          SpeakButton(
            speech: _speech,
            id: 'word',
            text: entry.word,
            tooltip: 'Play ${entry.word}',
          ),
          SpeakButton(
            speech: _speech,
            id: 'slow',
            text: entry.word,
            rate: VoiceService.slowRate,
            icon: Icons.slow_motion_video,
            tooltip: 'Play slowly',
          ),
        ],
      ),
      _voiceNote(),
      ..._senses(entry, nextExample),
      // The same spelling with other capitals ("march", "March"), or the word this
      // is a form of ("saw", "see").
      for (final other in lookup.entries.skip(1)) ...[
        const Divider(height: 32),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(other.word, style: theme.textTheme.titleLarge),
              ),
            ),
            if (other.word.toLowerCase() != entry.word.toLowerCase())
              SpeakButton(
                speech: _speech,
                id: 'word:${other.word}',
                text: other.word,
                tooltip: 'Play ${other.word}',
              ),
          ],
        ),
        ..._ipa(lookup, other),
        ..._senses(other, nextExample),
      ],
      if (!lookup.entries.any((e) => e.hasExample))
        const Padding(
          padding: EdgeInsets.only(top: 16),
          child: Text('No example sentence for this word yet.'),
        ),
    ];
  }

  List<Widget> _ipa(WordLookup lookup, DictionaryEntry entry) => [
    if (entry.hasPronunciation)
      if (lookup.ipa[entry.word.toLowerCase()] case final ipa?)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(ipa, style: AppTypography.ipa(context)),
        ),
  ];

  List<Widget> _senses(DictionaryEntry entry, int Function() nextExample) {
    final theme = Theme.of(context);
    final byPart = <String, List<DictionarySense>>{};
    for (final sense in entry.senses) {
      byPart.putIfAbsent(sense.partOfSpeech, () => []).add(sense);
    }
    var number = 0;
    return [
      for (final MapEntry(key: part, value: senses) in byPart.entries) ...[
        const SizedBox(height: 16),
        Text(
          partOfSpeechLabel(part),
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        for (final sense in senses) ...[
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${++number}. ${sense.definition}',
              style: theme.textTheme.bodyLarge,
            ),
          ),
          for (final text in sense.examples) _example(text, nextExample()),
          if (sense.examplesFromPassages && sense.examples.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Text(
                'From your reading passages',
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ],
    ];
  }

  Widget _example(String text, int index) => Padding(
    padding: const EdgeInsets.only(left: 16, top: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontStyle: FontStyle.italic),
          ),
        ),
        SpeakButton(
          speech: _speech,
          id: 'ex$index',
          text: text,
          tooltip: 'Play example',
        ),
      ],
    ),
  );
}
