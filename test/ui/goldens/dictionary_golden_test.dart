// Dictionary goldens: the tab and a word's page, phone and tablet, light and dark.
// Update on Linux: flutter test --update-goldens --tags golden
@Tags(['golden'])
library;

import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/models.dart';
import 'package:speech_coach/core/providers.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';
import 'package:speech_coach/ui/dictionary/dictionary_screen.dart';
import 'package:speech_coach/ui/dictionary/word_entry_screen.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

import '../../helpers/golden.dart';
import '../dictionary/dictionary_harness.dart';

/// A store with three words a day and two recent words.
class _Seeded extends InMemoryCoachStore {
  @override
  Future<Map<String, Object?>?> read(String key) async => switch (key) {
    DictionarySettingsRepository.settingsKey => {'count': 3},
    DictionarySettingsRepository.recentKey => {
      'words': ['castle', 'bath'],
    },
    _ => null,
  };
}

Widget _scenario(Widget screen, Size size, Brightness brightness) {
  final theme = brightness == Brightness.light
      ? AppTheme.light()
      : AppTheme.dark();
  return SizedBox.fromSize(
    size: size,
    child: ProviderScope(
      overrides: [
        ...dictionaryOverrides(store: _Seeded()),
        clockProvider.overrideWithValue(dictionaryNow),
        voiceServiceProvider.overrideWithValue(FakeVoiceService()),
        contentRepositoryProvider.overrideWithValue(
          FakeContentRepository(
            lexicon: const {
              'castle': [
                PhonemeSpec(ipa: 'k'),
                PhonemeSpec(ipa: 'ɑː', stress: 1),
                PhonemeSpec(ipa: 's'),
                PhonemeSpec(ipa: 'ə'),
                PhonemeSpec(ipa: 'l'),
              ],
            },
          ),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: withTestFonts(theme),
        home: screen,
      ),
    ),
  );
}

void main() {
  for (final (title, file, screen) in [
    ('Dictionary tab', 'dictionary', const DictionaryScreen()),
    (
      'Dictionary word',
      'dictionary_word',
      const WordEntryScreen(word: 'castle'),
    ),
  ]) {
    for (final (device, size) in [
      ('phone', goldenPhoneSize),
      ('tablet', goldenTabletSize),
    ]) {
      goldenTest(
        '$title on a $device',
        fileName: '${file}_$device',
        builder: () => GoldenTestGroup(
          columns: 2,
          children: [
            GoldenTestScenario(
              name: 'light',
              child: _scenario(screen, size, Brightness.light),
            ),
            GoldenTestScenario(
              name: 'dark',
              child: _scenario(screen, size, Brightness.dark),
            ),
          ],
        ),
      );
    }
  }
}
