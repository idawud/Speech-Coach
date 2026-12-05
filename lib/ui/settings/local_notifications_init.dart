/// Set-up shared by every user of local notifications (the daily reminder and the word
/// of the day). The plug-in is a singleton: a second `initialize` call would replace
/// the first one's tap callback, so it is initialised here, once.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../dictionary/dictionary_routes.dart';

final StreamController<String> _taps = StreamController<String>.broadcast();
Future<void>? _initialized;

/// Payloads of notifications tapped while the app is running (app paths to open).
Stream<String> get notificationTaps => _taps.stream;

/// Whether [payload] is a path this app opens from a notification.
bool _opensApp(String? payload) =>
    payload != null && payload.startsWith(dictionaryPath);

/// Initialises [plugin] once; later calls wait for the first. A failure is retried on
/// the next call.
Future<void> ensureNotificationsInitialized(
  FlutterLocalNotificationsPlugin plugin,
) => _initialized ??= () async {
  try {
    await plugin.initialize(
      settings: const InitializationSettings(
        // White silhouette (R1-release): Android draws small icons as an alpha mask.
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        // Ask only when the user switches a notification on, not at start-up.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        if (_opensApp(response.payload)) _taps.add(response.payload!);
      },
    );
  } catch (_) {
    _initialized = null;
    rethrow;
  }
}();

/// The payload of the notification that started the app, or null.
Future<String?> launchPayload(FlutterLocalNotificationsPlugin plugin) async {
  final details = await plugin.getNotificationAppLaunchDetails();
  if (details == null || !details.didNotificationLaunchApp) return null;
  final payload = details.notificationResponse?.payload;
  return _opensApp(payload) ? payload : null;
}

/// Lets tests initialise again.
@visibleForTesting
void resetNotificationsInit() => _initialized = null;

/// Asks to show notifications. True when allowed.
Future<bool> requestNotificationPermission(
  FlutterLocalNotificationsPlugin plugin,
) async {
  final android = plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  if (android != null) {
    // Android 13+: the POST_NOTIFICATIONS prompt; older: whether notifications
    // are switched on for the app.
    return await android.requestNotificationsPermission() ?? false;
  }
  final ios = plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();
  if (ios != null) {
    return await ios.requestPermissions(alert: true, sound: true) ?? false;
  }
  return false;
}

/// The device's zone from [zoneName], or a zone with the current offset of [now] when
/// the name is unknown. The time zone database must already be loaded.
Future<tz.Location> resolveLocation(
  Future<String> Function() zoneName,
  DateTime now,
) async {
  try {
    return tz.getLocation(await zoneName());
  } on Object catch (e) {
    debugPrint('Notifications: unknown time zone ($e); using a fixed offset.');
    return tz.Location('Local', [tz.minTime], [0], [
      tz.TimeZone(now.timeZoneOffset, isDst: false, abbreviation: 'LOCAL'),
    ]);
  }
}
