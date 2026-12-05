import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/dictionary/dictionary_repository.dart';
import '../../../data/dictionary/word_of_day.dart';
import '../../../data/dictionary/word_of_day_settings.dart';
import '../dictionary_providers.dart';
import 'word_of_day_scheduler.dart';

/// The word-of-the-day settings shown on the Settings screen: on or off, time of the
/// daily notification and words per day.
class WordOfDaySettingsSection extends ConsumerStatefulWidget {
  /// Creates the section.
  const WordOfDaySettingsSection({super.key});

  @override
  ConsumerState<WordOfDaySettingsSection> createState() =>
      _WordOfDaySettingsSectionState();
}

class _WordOfDaySettingsSectionState
    extends ConsumerState<WordOfDaySettingsSection> {
  static const _denied =
      'Notifications are off for this app. Turn them on in your phone '
      'settings to get words of the day.';
  static const _failed =
      "The word of the day couldn't be set. Please try again.";

  bool _busy = false;

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saves [settings] and refreshes whatever shows them.
  Future<void> _save(WordOfDaySettings settings) async {
    final repository = ref.read(dictionarySettingsRepositoryProvider);
    await repository.save(settings);
    if (mounted) ref.invalidate(wordOfDaySettingsProvider);
  }

  /// Books the notifications for [settings], then saves them. False on failure.
  Future<bool> _apply(WordOfDaySettings settings) async {
    final scheduler = ref.read(wordOfDaySchedulerProvider);
    final dictionaries = ref.read(dictionaryRepositoryProvider);
    try {
      await scheduler.schedule(settings, await dictionaries.load());
      if (mounted) await _save(settings);
      return true;
    } on Object catch (e) {
      debugPrint('Word of the day: not set ($e).');
      _say(_failed);
      return false;
    }
  }

  Future<void> _switch(WordOfDaySettings settings, bool on) => _run(() async {
    final scheduler = ref.read(wordOfDaySchedulerProvider);
    if (!on) {
      try {
        await scheduler.cancelAll();
      } on Exception {
        // Nothing to cancel on this device; still switch the setting off.
      }
      if (mounted) await _save(settings.copyWith(enabled: false));
      return;
    }
    try {
      if (!await scheduler.requestPermission()) {
        _say(_denied);
        return;
      }
    } on Exception {
      _say(_failed);
      return;
    }
    if (mounted) await _apply(settings.copyWith(enabled: true));
  });

  Future<void> _pickTime(WordOfDaySettings settings) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: settings.minutes ~/ 60,
        minute: settings.minutes % 60,
      ),
      helpText: 'Word of the day',
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    await _run(() => _apply(settings.copyWith(minutes: minutes)));
  }

  @override
  Widget build(BuildContext context) {
    final supported = ref.watch(wordOfDaySchedulerProvider).isSupported;
    final saved = ref.watch(wordOfDaySettingsProvider).value;
    final settings = saved ?? WordOfDaySettings.defaults;
    final ready = saved != null && !_busy;
    final adjustable = ready && supported && settings.enabled;
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.local_library_outlined),
          title: const Text('Word of the day'),
          subtitle: Text(
            supported
                ? 'A daily notification with new words. Open the app at least '
                      'every 4 weeks to keep them coming.'
                : 'Available on Android and iOS.',
          ),
          value: settings.enabled,
          onChanged: ready && (supported || settings.enabled)
              ? (on) => _switch(settings, on)
              : null,
        ),
        ListTile(
          leading: const Icon(Icons.schedule),
          title: const Text('Time'),
          enabled: adjustable,
          trailing: Text(
            MaterialLocalizations.of(context).formatTimeOfDay(
              TimeOfDay(
                hour: settings.minutes ~/ 60,
                minute: settings.minutes % 60,
              ),
            ),
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          onTap: () => _pickTime(settings),
        ),
        ListTile(
          leading: const Icon(Icons.format_list_numbered),
          title: const Text('Words per day'),
          enabled: adjustable,
          trailing: DropdownButton<int>(
            value: settings.count,
            underline: const SizedBox.shrink(),
            items: [
              for (var n = 1; n <= maxWordsPerDay; n++)
                DropdownMenuItem(value: n, child: Text('$n')),
            ],
            onChanged: adjustable
                ? (n) {
                    if (n != null && n != settings.count) {
                      _run(() => _apply(settings.copyWith(count: n)));
                    }
                  }
                : null,
          ),
        ),
      ],
    );
  }
}
