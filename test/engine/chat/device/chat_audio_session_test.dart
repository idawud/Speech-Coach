import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/device/chat_audio_session.dart';
import 'package:speech_coach/engine/chat/device/device_events.dart';
import 'package:speech_coach/engine/chat/fakes/fake_chat_audio_session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(audioSessionChannel, null)
      ..setMockStreamHandler(audioSessionEvents, null);
  });

  group('parseDeviceEvent', () {
    test('reads every event the native side sends', () {
      expect(parseDeviceEvent('focusLost'), DeviceEvent.focusLost);
      expect(parseDeviceEvent('focusGained'), DeviceEvent.focusGained);
      expect(parseDeviceEvent('callStarted'), DeviceEvent.callStarted);
      expect(parseDeviceEvent('callEnded'), DeviceEvent.callEnded);
      expect(
        parseDeviceEvent('route:bluetooth'),
        const DeviceEvent.route(AudioRoute.bluetooth),
      );
      expect(
        parseDeviceEvent('route:wired'),
        const DeviceEvent.route(AudioRoute.wired),
      );
      expect(
        parseDeviceEvent('route:builtIn'),
        const DeviceEvent.route(AudioRoute.builtIn),
      );
    });

    test('ignores anything else', () {
      expect(parseDeviceEvent('route:space'), isNull);
      expect(parseDeviceEvent('nonsense'), isNull);
      expect(parseDeviceEvent(3), isNull);
      expect(parseDeviceEvent(null), isNull);
    });
  });

  group('MethodChannelChatAudioSession', () {
    test('asks the platform', () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(audioSessionChannel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'acquireFocus' => false,
          'inCall' => true,
          'route' => 'wired',
          _ => null,
        };
      });
      final session = MethodChannelChatAudioSession();
      expect(await session.acquireFocus(), isFalse);
      expect(await session.inCall(), isTrue);
      expect(await session.route(), AudioRoute.wired);
      await session.releaseFocus();
      expect(calls, ['acquireFocus', 'inCall', 'route', 'releaseFocus']);
      expect(session.handlesFocus, isTrue);
    });

    test(
      'a platform that does not answer is quiet, and not trusted with focus',
      () async {
        final session = MethodChannelChatAudioSession();
        expect(await session.acquireFocus(), isTrue);
        expect(await session.inCall(), isFalse);
        expect(await session.route(), AudioRoute.builtIn);
        expect(session.handlesFocus, isFalse);
      },
    );

    test('a failing platform call is treated as nothing to report', () async {
      messenger.setMockMethodCallHandler(audioSessionChannel, (call) async {
        throw PlatformException(code: 'boom');
      });
      final session = MethodChannelChatAudioSession();
      expect(await session.inCall(), isFalse);
      expect(session.handlesFocus, isTrue);
    });

    test('events arrive parsed, and unknown ones are dropped', () async {
      late MockStreamHandlerEventSink sink;
      var cancelled = false;
      messenger.setMockStreamHandler(
        audioSessionEvents,
        MockStreamHandler.inline(
          onListen: (arguments, events) => sink = events,
          onCancel: (arguments) => cancelled = true,
        ),
      );
      final seen = <DeviceEvent>[];
      final subscription = MethodChannelChatAudioSession().events.listen(
        seen.add,
      );
      await Future<void>.delayed(Duration.zero);
      sink
        ..success('callStarted')
        ..success('mystery')
        ..success('route:bluetooth');
      await Future<void>.delayed(Duration.zero);
      expect(seen, [
        DeviceEvent.callStarted,
        const DeviceEvent.route(AudioRoute.bluetooth),
      ]);
      await subscription.cancel();
      await Future<void>.delayed(Duration.zero);
      expect(cancelled, isTrue);
    });
  });

  group('UnsupportedChatAudioSession', () {
    test('reports nothing and always grants the audio', () async {
      const session = UnsupportedChatAudioSession();
      expect(session.handlesFocus, isFalse);
      expect(await session.events.isEmpty, isTrue);
      expect(await session.acquireFocus(), isTrue);
      await session.releaseFocus();
      expect(await session.inCall(), isFalse);
      expect(await session.route(), AudioRoute.builtIn);
    });

    test('the platform choice follows Android', () {
      expect(
        platformChatAudioSession(android: true),
        isA<MethodChannelChatAudioSession>(),
      );
      expect(
        platformChatAudioSession(android: false),
        isA<UnsupportedChatAudioSession>(),
      );
    });
  });

  test('the fake holds and releases the audio', () async {
    final fake = FakeChatAudioSession();
    expect(await fake.acquireFocus(), isTrue);
    expect(fake.held, isTrue);
    await fake.releaseFocus();
    expect(fake.held, isFalse);
    fake.callOn = true;
    expect(await fake.acquireFocus(), isFalse);
    final seen = <DeviceEvent>[];
    final sub = fake.events.listen(seen.add);
    expect(fake.listening, isTrue);
    fake.emit(DeviceEvent.focusLost);
    expect(seen, [DeviceEvent.focusLost]);
    await sub.cancel();
  });
}
