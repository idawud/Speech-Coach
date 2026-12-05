import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contracts/navigation.dart';
import '../../core/providers.dart';
import '../../data/dictionary/dictionary.dart';
import '../../data/dictionary/word_of_day_settings.dart';
import '../coach/sounds/coach_speech.dart';
import '../shell/state_views.dart';
import '../theme/theme.dart';
import 'dictionary_providers.dart';
import 'dictionary_routes.dart';
import 'dictionary_widgets.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// The Dictionary tab: look a word up, hear the words of the day and go back to
/// recent words. [day] shows another day's words (from a tapped notification).
class DictionaryScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const DictionaryScreen({super.key, this.day});

  /// The day whose words to show; today when null.
  final DateTime? day;

  @override
  ConsumerState<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends ConsumerState<DictionaryScreen> {
  late final CoachSpeech _speech;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _speech = CoachSpeech(ref.read(voiceServiceProvider));
  }

  @override
  void dispose() {
    _search.dispose();
    _speech.dispose();
    super.dispose();
  }

  /// Opens the entry page of [word], remembering it when the dictionary has it.
  Future<void> _open(Dictionary dictionary, String word) async {
    // Something with a letter in it ("." and ".." are not page names).
    if (!RegExp('[A-Za-z]').hasMatch(word)) return;
    await _speech.stop();
    if (!mounted) return;
    context.push<void>(dictionaryWordPath(word.trim())).ignore();
    final entry = dictionary.lookup(word);
    if (entry == null) return;
    try {
      await ref
          .read(dictionarySettingsRepositoryProvider)
          .addRecent(entry.word);
      if (mounted) ref.invalidate(recentWordsProvider);
    } on Exception catch (e) {
      debugPrint('Dictionary: recent word not saved ($e).');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dictionary = ref.watch(dictionaryProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Dictionary')),
      body: switch (dictionary) {
        AsyncData(:final value) => _body(value),
        AsyncValue(error: != null, isLoading: false) => MessageView.error(
          title: "The dictionary couldn't be opened",
          onRetry: () => ref.invalidate(dictionaryProvider),
        ),
        _ => const LoadingView(message: 'Opening the dictionary…'),
      },
    );
  }

  Widget _body(Dictionary dictionary) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 8),
    children: [
      ReadingWidth(
        padding: const EdgeInsets.all(16),
        child: TextField(
          controller: _search,
          textInputAction: TextInputAction.search,
          autocorrect: false,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Look up a word',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (value) => _open(dictionary, value),
        ),
      ),
      ListenableBuilder(
        listenable: _search,
        builder: (context, _) {
          final query = _search.text.trim();
          return query.isEmpty
              ? _home(dictionary)
              : _suggestions(dictionary, query);
        },
      ),
    ],
  );

  Widget _suggestions(Dictionary dictionary, String query) {
    final words = dictionary.suggestions(query);
    if (words.isEmpty) {
      return ReadingWidth(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text("No words start with '$query'."),
      );
    }
    return Column(
      children: [
        for (final word in words)
          ReadingWidth(
            child: ListTile(
              title: Text(word),
              onTap: () => _open(dictionary, word),
            ),
          ),
      ],
    );
  }

  Widget _home(Dictionary dictionary) => Column(
    children: [
      _WordsOfDay(
        day: widget.day,
        speech: _speech,
        onOpen: (word) => _open(dictionary, word),
      ),
      _Recent(onOpen: (word) => _open(dictionary, word)),
    ],
  );
}

class _WordsOfDay extends ConsumerWidget {
  const _WordsOfDay({
    required this.day,
    required this.speech,
    required this.onOpen,
  });

  final DateTime? day;
  final CoachSpeech speech;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final today = DateTime(now.year, now.month, now.day);
    final date = day ?? today;
    final entries = ref.watch(wordsOfDayProvider(date)).value;
    if (entries == null || entries.isEmpty) return const SizedBox.shrink();
    final enabled = ref.watch(wordOfDaySettingsProvider).value?.enabled;
    final theme = Theme.of(context);
    final heading = date == today
        ? 'Word of the day'
        : 'Words for ${date.day} ${_months[date.month - 1]}';
    return ReadingWidth(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Semantics(
                header: true,
                child: Text(heading, style: theme.textTheme.titleMedium),
              ),
            ),
            for (final entry in entries)
              ListTile(
                title: Text(entry.word),
                subtitle: Text(
                  entry.senses.first.definition,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: SpeakButton(
                  speech: speech,
                  id: 'wotd:${entry.word}',
                  text: entry.word,
                  tooltip: 'Play ${entry.word}',
                ),
                onTap: () => onOpen(entry.word),
              ),
            if (enabled == false)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: TextButton(
                    onPressed: () =>
                        context.push<void>(AppRoutes.settings).ignore(),
                    child: const Text('Get these as a daily notification'),
                  ),
                ),
              )
            else
              const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _Recent extends ConsumerWidget {
  const _Recent({required this.onOpen});

  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentWordsProvider).value;
    if (recent == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      children: [
        ReadingWidth(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: Semantics(
              header: true,
              child: Text('Recent', style: theme.textTheme.titleMedium),
            ),
          ),
        ),
        if (recent.isEmpty)
          const ReadingWidth(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SizedBox(
              width: double.infinity,
              child: Text('Words you look up appear here'),
            ),
          )
        else
          for (final word in recent)
            ReadingWidth(
              child: ListTile(
                leading: const Icon(Icons.history),
                title: Text(word),
                onTap: () => onOpen(word),
              ),
            ),
      ],
    );
  }
}
