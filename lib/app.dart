import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers.dart';
import 'ui/chat/chat_ui_providers.dart';
import 'ui/dictionary/dictionary_providers.dart';
import 'ui/dictionary/word_of_day/word_of_day_scheduler.dart';
import 'ui/settings/reminder_scheduler.dart';
import 'ui/shell/app_router.dart';
import 'ui/shell/state_views.dart';
import 'ui/theme/app_theme.dart';

/// Root widget. Theme comes from U1's `AppTheme`, routes from U1's `appRouterProvider`.
///
/// Waits for [appStartupProvider] (database and model runtime) before building the
/// router, showing a loading screen meanwhile and an error screen with "Try again"
/// if start-up fails.
class CoachApp extends ConsumerWidget {
  /// Creates the app.
  const CoachApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (useFakes) return const _ReadyApp(); // nothing to open
    final startup = ref.watch(appStartupProvider);
    if (!startup.hasValue) {
      return MaterialApp(
        title: 'Speech Coach',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: Scaffold(
          body: startup.hasError && !startup.isLoading
              ? MessageView.error(
                  title: "The app couldn't start",
                  message:
                      'Your progress is safe. Restart the app or try again.',
                  onRetry: () => _retry(ref),
                )
              : const LoadingView(),
        ),
      );
    }
    return const _ReadyApp();
  }

  /// Re-runs the start-up steps that failed (a step that worked is kept).
  static void _retry(WidgetRef ref) {
    for (final step in [progressStoreProvider, recognizerStoreProvider]) {
      if (ref.read(step).hasError) ref.invalidate(step);
    }
    ref.invalidate(appStartupProvider);
  }
}

class _ReadyApp extends ConsumerWidget {
  const _ReadyApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Re-schedule the saved daily reminder once per launch (no rebuild on finish).
    ref.listen(reminderRestoreProvider, (_, _) {});
    // Top up the coming word-of-the-day notifications, also once per launch.
    ref.listen(wordOfDayRestoreProvider, (_, _) {});
    // Empty Chat's own clip folder once per launch (a crash may have left clips).
    ref.listen(chatClipsStartupProvider, (_, _) {});
    // A tapped notification carries the app path to open.
    ref.listen(notificationTapsProvider, (_, next) {
      final path = next.value;
      if (path != null) ref.read(appRouterProvider).go(path);
    });
    return MaterialApp.router(
      title: 'Speech Coach',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
