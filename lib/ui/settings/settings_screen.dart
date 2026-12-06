import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contracts/navigation.dart';
import '../../core/models/models.dart';
import '../../core/providers.dart';
import '../../data/chat/chat_backup.dart';
import '../../data/chat/chat_providers.dart';
import '../chat/chat_settings_section.dart';
import '../chat/chat_ui_providers.dart' show chatClipsProvider;
import '../chat/session/session_registry.dart';
import '../dictionary/dictionary_providers.dart';
import '../dictionary/word_of_day/word_of_day_controller.dart';
import '../dictionary/word_of_day/word_of_day_settings_section.dart';
import 'backup_files.dart';
import 'feedback.dart';
import 'licences_screen.dart';
import 'model_tier_section.dart';
import 'reminder_scheduler.dart';
import 'voice_section.dart';

/// Daily goal choices in minutes.
const List<int> dailyGoalChoices = [5, 10, 15, 20, 30];

/// Reminder time used when the reminder is first switched on (19:00).
const int defaultReminderMinutes = 19 * 60;

/// Text size range (multiplier of the 20 sp passage text).
const double minTextScale = 0.8, maxTextScale = 1.6;

/// Settings: practice (goal, reminder, text size), word of the day, privacy (keep recordings), scoring
/// model, British voice, chat, your data (export, import, delete), feedback and licences.
class SettingsScreen extends ConsumerWidget {
  /// Creates the screen.
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: switch (profile) {
        AsyncData(:final value) => _SettingsBody(profile: value),
        AsyncError() => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 16),
                const Text(
                  "Your settings couldn't be loaded.",
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => ref.invalidate(userProfileProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _SettingsBody extends ConsumerStatefulWidget {
  const _SettingsBody({required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends ConsumerState<_SettingsBody> {
  double? _dragScale;
  bool _busy = false;

  UserProfile get profile => widget.profile;

  Future<void> _update(UserProfile Function(UserProfile p) change) async {
    final repo = ref.read(progressRepositoryProvider);
    await repo.saveProfile(change(await repo.profile()));
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  static const _reminderFailed =
      "The reminder couldn't be set. Please try again.";

  Future<void> _setReminder(bool on) async {
    final scheduler = ref.read(reminderSchedulerProvider);
    if (!on) {
      try {
        await scheduler.cancel();
      } on Exception {
        // Nothing to cancel on this device; still switch the setting off.
      }
      await _update((p) => p.copyWith(reminderMinutes: null));
      return;
    }
    try {
      if (!await scheduler.requestPermission()) {
        _say(
          'Notifications are off for this app. Turn them on in your phone '
          'settings to get reminders.',
        );
        return;
      }
      final minutes = profile.reminderMinutes ?? defaultReminderMinutes;
      await scheduler.scheduleDaily(minutes);
      await _update((p) => p.copyWith(reminderMinutes: minutes));
    } on Exception {
      _say(_reminderFailed);
    }
  }

  Future<void> _pickReminderTime() async {
    final current = profile.reminderMinutes ?? defaultReminderMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: 'Daily reminder',
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    try {
      await ref.read(reminderSchedulerProvider).scheduleDaily(minutes);
    } on Exception {
      _say(_reminderFailed);
      return;
    }
    await _update((p) => p.copyWith(reminderMinutes: minutes));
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

  Future<void> _export() => _run(() async {
    final name = await _saveProgress(includeChat: true);
    if (name != null) _say('Progress saved as $name.');
  });

  /// Lets the user save the progress file; its name, or null when cancelled or failed.
  /// [includeChat] adds the saved conversations (text only); the feedback email
  /// does not, as it is meant to carry progress, not what the user said.
  Future<String?> _saveProgress({bool includeChat = false}) async {
    try {
      var json = await ref.read(progressRepositoryProvider).exportJson();
      if (includeChat) {
        json = await ChatBackup.addTo(json, ref.read(chatRepositoryProvider));
      }
      final name = backupFileName(ref.read(clockProvider)());
      final saved = await ref.read(backupFilesProvider).save(name, json);
      return saved ? name : null;
    } on Exception {
      _say("Your progress couldn't be saved. Please try again.");
      return null;
    }
  }

  Future<void> _sendFeedback(String to) async {
    final choice = await showFeedbackDialog(context);
    if (choice == null) return;
    await _run(() async {
      String? fileName;
      if (choice == FeedbackChoice.withProgress) {
        fileName = await _saveProgress();
        if (fileName == null) return;
      }
      final uri = feedbackMailto(to: to, attachedFileName: fileName);
      var opened = false;
      try {
        opened = await ref.read(emailLauncherProvider)(uri);
      } on Exception {
        opened = false;
      }
      if (!opened) {
        _say('No email app was found. Please write to $to.');
      }
    });
  }

  Future<void> _import() async {
    final ok = await _confirm(
      title: 'Import progress?',
      body:
          'This replaces all your current progress and settings with the '
          'backup file. It also replaces your saved conversations and stops '
          'a conversation that is open.',
      action: 'Choose file',
    );
    if (!ok) return;
    await _run(() async {
      try {
        final json = await ref.read(backupFilesProvider).pick();
        if (json == null) return;
        final repo = ref.read(progressRepositoryProvider);
        await _importAll(json);
        final minutes = (await repo.profile()).reminderMinutes;
        final scheduler = ref.read(reminderSchedulerProvider);
        if (minutes == null) {
          await scheduler.cancel();
        } else {
          await scheduler.scheduleDaily(minutes);
        }
        _say('Progress imported.');
      } on FormatException {
        _say("That file isn't a progress backup from this app.");
      } on Exception {
        _say("The backup couldn't be imported. Please try again.");
      }
    });
  }

  /// Imports progress and, when the file has them, conversations. The file is
  /// checked first; if the progress import then fails, the conversations are put
  /// back, so a failed import changes nothing.
  Future<void> _importAll(String json) async {
    final repo = ref.read(progressRepositoryProvider);
    // Check the whole file first, with the progress repository's own rules, so a
    // rejected file stops nothing and changes nothing.
    final chat = ChatBackup.parse(json); // throws FormatException when wrong
    _checkProgressPart(json);
    if (chat == null) {
      await repo.importJson(json);
      return;
    }
    // An open conversation stops first, as for Delete all.
    await ref.read(chatSessionRegistryProvider).stopAll();
    final chatRepo = ref.read(chatRepositoryProvider);
    final previous = await ChatBackup.apply(chat, chatRepo);
    try {
      await repo.importJson(json);
    } catch (_) {
      try {
        await chatRepo.replaceAll(previous ?? const []);
      } on Object catch (e) {
        debugPrint('Import: conversations not put back ($e).');
      }
      rethrow;
    }
  }

  /// The checks `importJson` makes before writing (a JSON object that decodes as a
  /// backup, with a supported schema version), so they can come first.
  static void _checkProgressPart(String json) {
    final Object? decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup must be a JSON object');
    }
    final ProgressBackup backup;
    try {
      backup = ProgressBackup.fromJson(decoded);
    } catch (e) {
      throw FormatException('Invalid backup: $e');
    }
    if (backup.schemaVersion < 1 ||
        backup.schemaVersion > ProgressBackup.currentSchemaVersion) {
      throw FormatException(
        'Unsupported backup schema ${backup.schemaVersion}',
      );
    }
  }

  Future<void> _deleteAll() async {
    final ok = await _confirm(
      title: 'Delete all your data?',
      body:
          'This deletes every reading, score, recording, conversation and '
          'setting on this phone. It cannot be undone. Export your progress '
          'first if you want a copy.',
      action: 'Delete everything',
    );
    if (!ok) return;
    await _run(() async {
      try {
        await ref.read(reminderSchedulerProvider).cancel();
      } on Exception {
        // Deleting the data matters more than a stale reminder.
      }
      try {
        await ref.read(wordOfDayControllerProvider).reset();
        ref.invalidate(wordOfDaySettingsProvider);
        ref.invalidate(recentWordsProvider);
      } on Exception catch (e) {
        debugPrint('Delete all: dictionary settings not cleared ($e).');
      }
      // An open conversation stops first: it must not go on recording, or save
      // itself, over what is deleted next.
      await ref.read(chatSessionRegistryProvider).stopAll();
      try {
        await ref.read(chatRepositoryProvider).deleteAll();
        await ref.read(chatSettingsRepositoryProvider).clear();
        ref.invalidate(chatSettingsProvider);
      } on Exception catch (e) {
        // Stop before the rest, so that trying again is still possible here.
        debugPrint('Delete all: chat data not deleted ($e).');
        _say("Your conversations couldn't be deleted. Please try again.");
        return;
      }
      // A leftover clip is removed at the next Chat start-up anyway, so it must
      // not stop the rest of the deletion.
      await ref.read(chatClipsProvider).tryClear();
      await ref.read(progressRepositoryProvider).deleteAll();
      _say('All your data was deleted.');
      // Settings is pushed over the tabs, so going back would not run the router's
      // first-run check: go Home now and let it send the user to onboarding.
      if (mounted) GoRouter.maybeOf(context)?.go(AppRoutes.home);
    });
  }

  void _openLicences() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(AppRoutes.licences);
    } else {
      Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const LicencesScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final scheduler = ref.watch(reminderSchedulerProvider);
    final reminderOn = profile.reminderMinutes != null;
    final reminder = profile.reminderMinutes ?? defaultReminderMinutes;
    final scale = _dragScale ?? profile.textScale;
    final goals = {...dailyGoalChoices, profile.dailyGoalMinutes}.toList()
      ..sort();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const _Header('Practice'),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Daily goal'),
              trailing: DropdownButton<int>(
                value: profile.dailyGoalMinutes,
                underline: const SizedBox.shrink(),
                items: [
                  for (final g in goals)
                    DropdownMenuItem(value: g, child: Text('$g min')),
                ],
                onChanged: (g) {
                  if (g != null) {
                    _update((p) => p.copyWith(dailyGoalMinutes: g));
                  }
                },
              ),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_outlined),
              title: const Text('Daily reminder'),
              subtitle: Text(
                scheduler.isSupported
                    ? 'A local notification. Nothing is sent anywhere.'
                    : 'Reminders are available on Android and iOS.',
              ),
              value: reminderOn,
              onChanged: scheduler.isSupported || reminderOn
                  ? _setReminder
                  : null,
            ),
            ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('Reminder time'),
              enabled: reminderOn && scheduler.isSupported,
              trailing: Text(
                MaterialLocalizations.of(context).formatTimeOfDay(
                  TimeOfDay(hour: reminder ~/ 60, minute: reminder % 60),
                ),
                style: t.bodyLarge,
              ),
              onTap: _pickReminderTime,
            ),
            ListTile(
              leading: const Icon(Icons.format_size),
              title: const Text('Passage text size'),
              trailing: Text('${(scale * 100).round()}%'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Slider(
                    value: scale.clamp(minTextScale, maxTextScale),
                    min: minTextScale,
                    max: maxTextScale,
                    divisions: 8,
                    label: '${(scale * 100).round()}%',
                    semanticFormatterCallback: (v) =>
                        'Text size ${(v * 100).round()} percent',
                    onChanged: (v) => setState(() => _dragScale = v),
                    onChangeEnd: (v) async {
                      await _update((p) => p.copyWith(textScale: v));
                      if (mounted) setState(() => _dragScale = null);
                    },
                  ),
                  Text(
                    'On Thursday we walked by the river.',
                    style: t.bodyLarge?.copyWith(fontSize: 20 * scale),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            const _Header('Word of the day'),
            const WordOfDaySettingsSection(),
            const _Header('Privacy'),
            SwitchListTile(
              secondary: const Icon(Icons.mic_none),
              title: const Text('Keep recordings'),
              subtitle: const Text(
                'Off: each recording is deleted as soon as it is scored. '
                'Recordings never leave your phone.',
              ),
              value: profile.keepRecordings,
              onChanged: (v) => _update((p) => p.copyWith(keepRecordings: v)),
            ),
            const _Header('Scoring model'),
            ModelTierSection(profile: profile),
            const _Header('British voice'),
            const VoiceSection(),
            const _Header('Chat'),
            const ChatSettingsSection(),
            const _Header('Your data'),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Export progress'),
              subtitle: const Text(
                'Save a backup file. Recordings are not included.',
              ),
              enabled: !_busy,
              onTap: _export,
            ),
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Import progress'),
              subtitle: const Text('Restore from a backup file.'),
              enabled: !_busy,
              onTap: _import,
            ),
            ListTile(
              leading: Icon(Icons.delete_forever_outlined, color: scheme.error),
              title: Text(
                'Delete all data',
                style: TextStyle(color: scheme.error),
              ),
              subtitle: const Text(
                'Readings, scores, recordings and settings on this phone.',
              ),
              enabled: !_busy,
              onTap: _deleteAll,
            ),
            const _Header('About'),
            _FeedbackTile(enabled: !_busy, onSend: _sendFeedback),
            ListTile(
              leading: const Icon(Icons.gavel_outlined),
              title: const Text('Licences'),
              subtitle: const Text(
                'Models, dictionary, voices, fonts and packages',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _openLicences,
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackTile extends ConsumerWidget {
  const _FeedbackTile({required this.enabled, required this.onSend});

  final bool enabled;
  final void Function(String to) onSend;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = ref.watch(feedbackEmailProvider);
    return ListTile(
      leading: const Icon(Icons.feedback_outlined),
      title: const Text('Send feedback'),
      subtitle: Text(
        to == null
            ? 'Not available in this build.'
            : 'Write to us from your mail app. Nothing is sent automatically.',
      ),
      enabled: enabled && to != null,
      onTap: to == null ? null : () => onSend(to),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    ),
  );
}
