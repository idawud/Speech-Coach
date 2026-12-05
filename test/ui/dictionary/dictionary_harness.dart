// Provider overrides for tests that show dictionary screens.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:speech_coach/core/contracts/navigation.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/data/dictionary/dictionary_repository.dart';
import 'package:speech_coach/data/dictionary/word_of_day_settings.dart';
import 'package:speech_coach/ui/dictionary/dictionary_routes.dart';
import 'package:speech_coach/ui/dictionary/dictionary_screen.dart';
import 'package:speech_coach/ui/dictionary/word_entry_screen.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

import '../../data/dictionary/sample_dictionary.dart';

/// The sample dictionary and an in-memory store.
List<Override> dictionaryOverrides({
  DictionaryRepository? repository,
  CoachStore? store,
}) => [
  dictionaryRepositoryProvider.overrideWithValue(
    repository ?? InMemoryDictionaryRepository(sampleDictionary()),
  ),
  dictionaryStoreProvider.overrideWithValue(store ?? InMemoryCoachStore()),
];

/// Fixed "now" for dictionary tests.
DateTime dictionaryNow() => DateTime(2026, 12, 5, 9, 30);

/// The app's dictionary routes (and a Settings stub) starting at [location].
Widget dictionaryApp({
  String location = dictionaryPath,
  required List<Override> overrides,
}) {
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(
        path: dictionaryPath,
        builder: (c, s) =>
            DictionaryScreen(day: parseDay(s.uri.queryParameters['day'])),
        routes: [
          GoRoute(
            path: 'word/:word',
            builder: (c, s) => WordEntryScreen(word: s.pathParameters['word']!),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (c, s) => const Scaffold(body: Text('settings stub')),
      ),
    ],
  );
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  );
}
