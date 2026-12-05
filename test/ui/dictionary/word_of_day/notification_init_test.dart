// The shared notification set-up and the plug-in adapter, on mocked channels.
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/ui/dictionary/dictionary_providers.dart';
import 'package:speech_coach/ui/dictionary/dictionary_routes.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/local_notifications_word_of_day_scheduler.dart';
import 'package:speech_coach/ui/dictionary/word_of_day/word_of_day_scheduler.dart';
import 'package:speech_coach/ui/settings/local_notifications_init.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'recording_word_of_day_scheduler.dart';

const _channel = MethodChannel('dexterous.com/flutter/local_notifications');
const _tzChannel = MethodChannel('flutter_timezone');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<MethodCall> calls;
  Map<String, Object?>? launch;
  var failInit = false;

  setUp(() {
    calls = [];
    launch = null;
    failInit = false;
    resetNotificationsInit();
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    messenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call);
      if (call.method == 'initialize' && failInit) {
        throw PlatformException(code: 'init');
      }
      return switch (call.method) {
        'initialize' || 'requestNotificationsPermission' => true,
        'getNotificationAppLaunchDetails' => launch,
        _ => null,
      };
    });
    messenger.setMockMethodCallHandler(
      _tzChannel,
      (call) async => 'Europe/London',
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(_channel, null);
    messenger.setMockMethodCallHandler(_tzChannel, null);
  });

  Future<void> tap(String? payload) => messenger.handlePlatformMessage(
    _channel.name,
    const StandardMethodCodec().encodeMethodCall(
      MethodCall('didReceiveNotificationResponse', {
        'notificationId': 2000,
        'payload': payload,
        'notificationResponseType': 0,
      }),
    ),
    (_) {},
  );

  Map<String, Object?> launched(String? payload, {bool did = true}) => {
    'notificationLaunchedApp': did,
    'notificationResponse': {
      'notificationId': 2000,
      'payload': payload,
      'notificationResponseType': 0,
    },
  };

  int inits() => calls.where((c) => c.method == 'initialize').length;

  test('initialises once and retries after a failure', () async {
    final plugin = FlutterLocalNotificationsPlugin();
    failInit = true;
    await expectLater(
      ensureNotificationsInitialized(plugin),
      throwsA(isA<PlatformException>()),
    );
    failInit = false;
    await Future.wait([
      ensureNotificationsInitialized(plugin),
      ensureNotificationsInitialized(plugin),
    ]);
    await PluginWordNotifications().initialize();
    expect(inits(), 2);
  });

  test('passes on only taps that open the dictionary', () async {
    final taps = <String>[];
    final sub = notificationTaps.listen(taps.add);
    addTearDown(sub.cancel);
    await ensureNotificationsInitialized(FlutterLocalNotificationsPlugin());
    await tap(null);
    await tap('/settings');
    await tap('/dictionary?day=2026-12-05');
    await pumpEventQueue();
    expect(taps, ['/dictionary?day=2026-12-05']);
  });

  test('reads the payload that started the app', () async {
    final plugin = FlutterLocalNotificationsPlugin();
    expect(await launchPayload(plugin), isNull);
    launch = launched('/dictionary?day=2026-12-05', did: false);
    expect(await launchPayload(plugin), isNull);
    launch = launched(null);
    expect(await launchPayload(plugin), isNull);
    launch = launched('/dictionary?day=2026-12-05');
    expect(await launchPayload(plugin), '/dictionary?day=2026-12-05');
  });

  test('the tap provider yields the launch payload, then taps', () async {
    launch = launched('/dictionary?day=2026-12-04');
    final container = ProviderContainer(
      overrides: [
        wordOfDaySchedulerProvider.overrideWithValue(
          RecordingWordOfDayScheduler(),
        ),
      ],
    );
    addTearDown(container.dispose);
    final seen = <String>[];
    container.listen(notificationTapsProvider, (_, next) {
      final value = next.value;
      if (value != null) seen.add(value);
    });
    await pumpEventQueue();
    await tap('/dictionary?day=2026-12-05');
    await pumpEventQueue();
    expect(seen, ['/dictionary?day=2026-12-04', '/dictionary?day=2026-12-05']);
  });

  test('no taps where unsupported or when the plug-in fails', () async {
    for (final supported in [false, true]) {
      failInit = true;
      final container = ProviderContainer(
        overrides: [
          wordOfDaySchedulerProvider.overrideWithValue(
            RecordingWordOfDayScheduler(supported: supported),
          ),
        ],
      );
      addTearDown(container.dispose);
      final sub = container.listen(notificationTapsProvider, (_, _) {});
      await pumpEventQueue();
      expect(sub.read().value, isNull);
      expect(sub.read().hasError, isFalse);
    }
    expect(inits(), 1);
  });

  test('the adapter schedules one-shot inexact notifications', () async {
    tzdata.initializeTimeZones();
    final n = PluginWordNotifications();
    await n.initialize();
    expect(await n.requestPermission(), isTrue);
    expect(await n.localTimeZone(), 'Europe/London');
    await n.scheduleOnce(
      id: 2003,
      title: 'Word of the day: bath',
      body: 'a wash',
      bigText: 'a long wash',
      payload: dictionaryDayLink(DateTime(2030, 1, 5)),
      at: tz.TZDateTime(tz.getLocation('Europe/London'), 2030, 1, 5, 8),
    );
    await n.cancel(2003);
    final args =
        (calls.singleWhere((c) => c.method == 'zonedSchedule').arguments as Map)
            .cast<String, Object?>();
    expect(args['id'], 2003);
    expect(args['payload'], '/dictionary?day=2030-01-05');
    expect(args['matchDateTimeComponents'], isNull);
    final android = (args['platformSpecifics'] as Map).cast<String, Object?>();
    expect(android['channelId'], PluginWordNotifications.channelId);
    expect(
      android['scheduleMode'],
      AndroidScheduleMode.inexactAllowWhileIdle.name,
    );
    expect((android['styleInformation'] as Map)['bigText'], 'a long wash');
    expect((calls.last.arguments as Map)['id'], 2003);
  });

  test('the adapter reads pending and shown notifications', () async {
    messenger.setMockMethodCallHandler(
      _channel,
      (call) async => switch (call.method) {
        'pendingNotificationRequests' => [
          {'id': 2001, 'title': 't', 'body': 'b', 'payload': '/dictionary'},
        ],
        'getActiveNotifications' => [
          {'id': 2000, 'title': 't', 'body': 'b'},
        ],
        _ => null,
      },
    );
    final n = PluginWordNotifications();
    expect(await n.pending(), {2001: '/dictionary'});
    expect(await n.shown(), {2000});

    messenger.setMockMethodCallHandler(
      _channel,
      (call) async => throw PlatformException(code: 'no'),
    );
    expect(await n.shown(), isEmpty);
    await expectLater(n.pending(), throwsA(isA<PlatformException>()));
  });

  test('dictionary links', () {
    expect(dictionaryWordPath("can't stop"), "/dictionary/word/can't%20stop");
    expect(
      dictionaryDayLink(DateTime(2026, 3, 7)),
      '/dictionary?day=2026-03-07',
    );
    expect(parseDay('2026-03-07'), DateTime(2026, 3, 7));
    final payload = LocalNotificationsWordOfDayScheduler.payloadFor(
      DateTime(2026, 3, 7, 8, 5),
    );
    expect(payload, '/dictionary?day=2026-03-07&at=0805');
    expect(
      parseDay(Uri.parse(payload).queryParameters['day']),
      DateTime(2026, 3, 7),
    );
    for (final bad in [null, '', '2026-3-7', '2026-13-01', '2026-02-30', 'x']) {
      expect(parseDay(bad), isNull, reason: '$bad');
    }
  });
}
