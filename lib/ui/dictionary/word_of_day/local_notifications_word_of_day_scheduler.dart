import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../data/dictionary/dictionary.dart';
import '../../../data/dictionary/word_of_day.dart';
import '../../../data/dictionary/word_of_day_settings.dart';
import '../../settings/local_notifications_init.dart';
import '../dictionary_routes.dart';
import '../part_of_speech.dart';
import 'word_of_day_scheduler.dart';

/// The plug-in calls [LocalNotificationsWordOfDayScheduler] needs, behind a seam so
/// tests can check the scheduling without a device.
abstract interface class WordNotifications {
  /// Sets up the plug-in. Called before anything else.
  Future<void> initialize();

  /// The device's IANA time zone.
  Future<String> localTimeZone();

  /// Asks to show notifications. True when allowed.
  Future<bool> requestPermission();

  /// Shows one notification at [at].
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required String bigText,
    required String payload,
    required tz.TZDateTime at,
  });

  /// Notifications booked and not yet shown: id to payload.
  Future<Map<int, String?>> pending();

  /// Ids of notifications now in the tray. Empty when the platform cannot say.
  Future<Set<int>> shown();

  /// Cancels the notification with [id]. This also removes it from the tray if it
  /// has been shown (Android and iOS alike).
  Future<void> cancel(int id);
}

/// [WordNotifications] on `flutter_local_notifications` and `flutter_timezone`.
class PluginWordNotifications implements WordNotifications {
  /// Creates the adapter; [plugin] is injectable for tests.
  PluginWordNotifications({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Android notification channel.
  static const channelId = 'word_of_the_day';

  /// Channel name shown in Android's notification settings.
  static const channelName = 'Word of the day';

  @override
  Future<void> initialize() => ensureNotificationsInitialized(_plugin);

  @override
  Future<String> localTimeZone() async =>
      (await FlutterTimezone.getLocalTimezone()).identifier;

  @override
  Future<bool> requestPermission() => requestNotificationPermission(_plugin);

  @override
  Future<void> scheduleOnce({
    required int id,
    required String title,
    required String body,
    required String bigText,
    required String payload,
    required tz.TZDateTime at,
  }) => _plugin.zonedSchedule(
    id: id,
    title: title,
    body: body,
    payload: payload,
    scheduledDate: at,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: 'New words to learn each day.',
        styleInformation: BigTextStyleInformation(bigText),
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    ),
    // Inexact: a word nudge does not need SCHEDULE_EXACT_ALARM.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
  );

  @override
  Future<Map<int, String?>> pending() async => {
    for (final r in await _plugin.pendingNotificationRequests())
      r.id: r.payload,
  };

  @override
  Future<Set<int>> shown() async {
    try {
      return {for (final n in await _plugin.getActiveNotifications()) ?n.id};
    } on Object catch (e) {
      debugPrint('Word of the day: cannot read the tray ($e).');
      return const {};
    }
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}

/// [WordOfDayScheduler] on local notifications. Each day's words differ, so it books
/// one-shot notifications for the next [horizonDays] days; the app tops them up at
/// every launch (see `wordOfDayRestoreProvider`).
///
/// Re-booking must not clear a notification the user has not read yet. Cancelling an
/// id also removes its shown notification, so only ids that are still pending are
/// cancelled, each date has its own id, and a day that is already in the tray is not
/// booked again.
class LocalNotificationsWordOfDayScheduler implements WordOfDayScheduler {
  /// Creates the scheduler. [notifications] and [now] are injectable for tests.
  LocalNotificationsWordOfDayScheduler({
    WordNotifications? notifications,
    DateTime Function()? now,
  }) : _notifications = notifications ?? PluginWordNotifications(),
       _now = now ?? DateTime.now;

  /// Notification ids are [firstId] to `firstId + idSlots - 1`.
  static const firstId = 2000, idSlots = 1000;

  /// The id for [date]'s notification (only the date is used). It stays the same
  /// however often the days are re-booked.
  static int idFor(DateTime date) =>
      firstId +
      DateTime.utc(
            date.year,
            date.month,
            date.day,
          ).difference(DateTime.utc(2026)).inDays %
          idSlots;

  /// Days booked ahead. With the daily reminder this stays well under iOS's limit of
  /// 64 pending notifications.
  static const horizonDays = 28;

  final WordNotifications _notifications;
  final DateTime Function() _now;
  Future<tz.Location>? _ready;

  /// Tail of the operation queue, so a cancel never interleaves with a schedule.
  Future<void> _queue = Future<void>.value();

  @override
  bool get isSupported => true;

  Future<tz.Location> _init() => _ready ??= () async {
    try {
      await _notifications.initialize();
      tzdata.initializeTimeZones();
      return await resolveLocation(_notifications.localTimeZone, _now());
    } catch (_) {
      _ready = null; // try again next time
      rethrow;
    }
  }();

  Future<void> _enqueue(Future<void> Function() action) {
    final next = _queue.then((_) => action());
    _queue = next.catchError((Object _) {});
    return next;
  }

  @override
  Future<bool> requestPermission() async {
    await _init();
    return _notifications.requestPermission();
  }

  @override
  Future<void> schedule(
    WordOfDaySettings settings,
    Dictionary dictionary,
  ) => _enqueue(() async {
    final location = await _init();
    final now = tz.TZDateTime.from(_now(), location);
    // A booking that is due but not yet delivered (inexact alarms run late) is
    // left to arrive.
    await _cancelPending(
      keep: (payload) {
        if (!settings.enabled) return false;
        final due = _dueTime(location, payload);
        return due != null && !due.isAfter(now);
      },
    );
    if (!settings.enabled) return;
    final shown = await _notifications.shown();
    for (var i = 0; i < horizonDays; i++) {
      // Calendar fields, not added hours, so BST / GMT keeps the same time.
      final at = tz.TZDateTime(
        location,
        now.year,
        now.month,
        now.day + i,
        settings.minutes ~/ 60,
        settings.minutes % 60,
      );
      if (!at.isAfter(now)) continue;
      final date = DateTime(now.year, now.month, now.day + i);
      final id = idFor(date);
      if (shown.contains(id)) continue;
      final entries = [
        for (final word in wordsOfDay(
          dictionary.wordOfDayCandidates,
          date,
          settings.count,
        ))
          ?dictionary.lookup(word),
      ];
      if (entries.isEmpty) continue;
      await _notifications.scheduleOnce(
        id: id,
        title: formatTitle(entries),
        body: formatBody(entries),
        bigText: formatBigText(entries),
        payload: payloadFor(at),
        at: at,
      );
    }
  });

  @override
  Future<void> cancelAll() => _enqueue(() async {
    await _init();
    await _cancelPending(keep: (_) => false);
  });

  // Only this feature's ids (the plug-in's cancelAll would also drop the reminder),
  // and only pending ones, so shown notifications stay in the tray.
  Future<void> _cancelPending({
    required bool Function(String? payload) keep,
  }) async {
    for (final MapEntry(key: id, value: payload)
        in (await _notifications.pending()).entries) {
      if (id < firstId || id >= firstId + idSlots || keep(payload)) continue;
      await _notifications.cancel(id);
    }
  }

  /// The payload of the notification booked for [at]: the day's link, plus the time
  /// so a later re-booking can tell whether it is already due.
  static String payloadFor(DateTime at) {
    final hour = '${at.hour}'.padLeft(2, '0');
    final minute = '${at.minute}'.padLeft(2, '0');
    return '${dictionaryDayLink(at)}&at=$hour$minute';
  }

  static tz.TZDateTime? _dueTime(tz.Location location, String? payload) {
    final query = Uri.tryParse(payload ?? '')?.queryParameters;
    final day = parseDay(query?['day']);
    final time = int.tryParse(query?['at'] ?? '');
    if (day == null || time == null) return null;
    return tz.TZDateTime(
      location,
      day.year,
      day.month,
      day.day,
      time ~/ 100,
      time % 100,
    );
  }

  static String _cut(String text, int limit) => text.length <= limit
      ? text
      : '${text.substring(0, limit - 1).trimRight()}…';

  /// Notification title for a day's [entries].
  static String formatTitle(List<DictionaryEntry> entries) =>
      entries.length == 1
      ? 'Word of the day: ${entries.single.word}'
      : 'Your ${entries.length} words for today';

  /// Collapsed text: the definition of a single word, else the words.
  static String formatBody(List<DictionaryEntry> entries) => entries.length == 1
      ? _cut(entries.single.senses.first.definition, 100)
      : entries.map((e) => e.word).join(', ');

  /// Expanded text: the whole definition, or one short line per word.
  static String formatBigText(List<DictionaryEntry> entries) {
    if (entries.length == 1) return entries.single.senses.first.definition;
    return [
      for (final e in entries)
        _cut(
          '${e.word} (${partOfSpeechLabel(e.senses.first.partOfSpeech)}): '
          '${e.senses.first.definition}',
          80,
        ),
    ].join('\n');
  }
}

/// Local notifications on Android and iOS; [UnavailableWordOfDayScheduler] elsewhere.
/// Uses the real OS, like `platformReminderScheduler`.
WordOfDayScheduler platformWordOfDayScheduler({bool? mobile}) {
  final isMobile = mobile ?? (Platform.isAndroid || Platform.isIOS);
  return isMobile
      ? LocalNotificationsWordOfDayScheduler()
      : const UnavailableWordOfDayScheduler();
}
