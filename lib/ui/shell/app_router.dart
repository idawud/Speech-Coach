import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contracts/navigation.dart';
import '../../core/contracts/progress_repository.dart';
import '../../core/providers.dart';
import '../chat/chat_routes.dart';
import '../chat/chat_screen.dart';
import '../chat/chat_session_screen.dart';
import '../chat/patterns/speech_pattern_card.dart';
import '../chat/summary/chat_summary_screen.dart';
import '../coach/coach_hub_screen.dart';
import '../coach/coach_routes.dart';
import '../coach/coach_sections.dart';
import '../dictionary/dictionary_routes.dart';
import '../dictionary/dictionary_screen.dart';
import '../dictionary/word_entry_screen.dart';
import '../fix/fix_screen.dart';
import '../home/home_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../practise/practise_screen.dart';
import '../progress/progress_screen.dart';
import '../read/read_screen.dart';
import '../results/results_screen.dart';
import '../settings/licences_screen.dart';
import '../settings/settings_screen.dart';
import '../theme/responsive.dart';

/// Tab paths that need the first-run flow finished first.
const _gatedPaths = {
  AppRoutes.home,
  AppRoutes.practise,
  AppRoutes.progress,
  coachPath,
  chatPath,
  dictionaryPath,
  AppRoutes.settings,
  AppRoutes.licences,
};

/// Sends the user to onboarding until `UserProfile.onboardingDone` is true. Only the
/// tab routes, Settings and Licences are gated: Read (used by placement), Results, Fix and Onboarding are not.
/// If the profile cannot be read, the app opens normally rather than locking the user out.
@visibleForTesting
Future<String?> onboardingRedirect(
  ProgressRepository progress,
  String location,
) async {
  final gated =
      _gatedPaths.contains(location) ||
      location.startsWith('$coachPath/') ||
      location.startsWith('$chatPath/') ||
      location.startsWith('$dictionaryPath/');
  if (!gated) return null;
  try {
    final profile = await progress.profile();
    return profile.onboardingDone ? null : AppRoutes.onboarding;
  } on Object {
    return null;
  }
}

/// The app router (seeded by W0 with every route in `AppRoutes`; U1 owns it).
/// Tabs use a stateful shell, in this order: Home, Practise, Progress, Coach, Chat,
/// Dictionary (branch index = tab index). Settings (with Licences under it, opened from
/// the gear on Home), Read, Results, Fix, the chat session and Onboarding are
/// full-screen.
/// Until onboarding is done the tab routes redirect to [AppRoutes.onboarding].
/// The Practise tab takes an optional `?tab=library|sounds|review` query.
/// The Coach tab's path is [coachPath] until `AppRoutes.coach` is added to the
/// contracts (see docs/contract-requests/u1-coach.md). The Dictionary tab's path is
/// [dictionaryPath] (docs/contract-requests/dictionary.md); it takes an optional
/// `?day=YYYY-MM-DD` query. The Chat tab's path is [chatPath]
/// (docs/contract-requests/chat.md).
final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    redirect: (context, state) => onboardingRedirect(
      ref.read(progressRepositoryProvider),
      state.matchedLocation,
    ),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.practise,
                builder: (context, state) => PractiseScreen(
                  initialTab: PractiseTab.fromQuery(
                    state.uri.queryParameters['tab'],
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.progress,
                builder: (context, state) => const ProgressScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: coachPath,
                builder: (context, state) => const CoachScreen(),
                routes: [
                  for (final s in coachSections)
                    GoRoute(
                      path: s.id,
                      builder: (context, state) => s.builder(context),
                    ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: chatPath,
                builder: (context, state) => const ChatScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: dictionaryPath,
                builder: (context, state) => DictionaryScreen(
                  day: parseDay(state.uri.queryParameters['day']),
                ),
                routes: [
                  GoRoute(
                    path: 'word/:word',
                    builder: (context, state) =>
                        WordEntryScreen(word: state.pathParameters['word']!),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'licences',
            builder: (context, state) => const LicencesScreen(),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: chatSessionPath,
        builder: (context, state) => switch (state.extra) {
          final ChatSessionArgs args => ChatSessionScreen(args: args),
          _ => const MissingArgumentsScreen(),
        },
      ),
      GoRoute(
        path: chatSpeechHelpPath,
        builder: (context, state) => const SpeechHelpScreen(),
      ),
      GoRoute(
        path: chatSummaryRoute,
        builder: (context, state) =>
            switch (int.tryParse(state.pathParameters['id'] ?? '')) {
              final int id => ChatSummaryScreen(id: id),
              _ => const MissingArgumentsScreen(),
            },
      ),
      GoRoute(
        path: AppRoutes.read,
        builder: (context, state) => switch (state.extra) {
          final ReadArgs args => ReadScreen(args: args),
          _ => const MissingArgumentsScreen(),
        },
      ),
      GoRoute(
        path: AppRoutes.results,
        builder: (context, state) => switch (state.extra) {
          final ResultsArgs args => ResultsScreen(args: args),
          _ => const MissingArgumentsScreen(),
        },
      ),
      GoRoute(
        path: AppRoutes.fix,
        builder: (context, state) => switch (state.extra) {
          final FixArgs args => FixScreen(args: args),
          _ => const MissingArgumentsScreen(),
        },
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Navigation shell: Home, Practise, Progress, Coach, Chat, Dictionary. A bottom
/// navigation bar on phones and portrait tablets; a navigation rail from
/// [Breakpoints.rail] wide. `_tabs` order must match the branch order in the router
/// (Coach is index 3, Chat 4, Dictionary 5).
class AppShell extends StatelessWidget {
  /// Creates the shell around [shell].
  const AppShell({super.key, required this.shell});

  /// The tab navigator.
  final StatefulNavigationShell shell;

  static const _tabs = [
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.menu_book_outlined, Icons.menu_book, 'Practise'),
    (Icons.insights_outlined, Icons.insights, 'Progress'),
    (Icons.record_voice_over_outlined, Icons.record_voice_over, 'Coach'),
    (Icons.forum_outlined, Icons.forum, 'Chat'),
    (Icons.local_library_outlined, Icons.local_library, 'Dictionary'),
  ];

  /// Used on the bottom bar when "Dictionary" would break in the middle of the word:
  /// phones narrower than 360 dp, or large text on narrow phones.
  static const _shortDictionaryLabel = 'Define';

  static String _barLabel(BuildContext context, String label) {
    if (label != 'Dictionary') return label;
    // The label needs about 5 times its (scaled, capped by Material) font size.
    final scale = MediaQuery.textScalerOf(context)
        .scale(12)
        .clamp(12, 12 * 1.3);
    final slot = MediaQuery.sizeOf(context).width / _tabs.length;
    return slot < scale * 5 ? _shortDictionaryLabel : label;
  }

  void _select(int i) =>
      shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    if (context.windowSize == WindowSize.expanded) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: shell.currentIndex,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final (icon, selected, label) in _tabs)
                    NavigationRailDestination(
                      icon: Icon(icon),
                      selectedIcon: Icon(selected),
                      label: Text(label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: shell),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _select,
        destinations: [
          for (final (icon, selected, label) in _tabs)
            NavigationDestination(
              icon: Icon(icon),
              selectedIcon: Icon(selected),
              label: _barLabel(context, label),
            ),
        ],
      ),
    );
  }
}

/// Shown when a route that needs `extra` arguments is opened without them
/// (e.g. after the app is restored from a deep link).
class MissingArgumentsScreen extends StatelessWidget {
  /// Creates the screen.
  const MissingArgumentsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: TextButton(
          onPressed: () => context.go(AppRoutes.home),
          child: const Text('Something went wrong. Back to Home'),
        ),
      ),
    );
  }
}
