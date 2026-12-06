import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/device/device_events.dart';
import 'package:speech_coach/engine/chat/device/interruption_machine.dart';
import 'package:speech_coach/engine/chat/device/long_session_guard.dart';

void main() {
  group('InterruptionMachine', () {
    late InterruptionMachine machine;
    setUp(() => machine = InterruptionMachine());

    test('every interruption names why the conversation pauses', () {
      expect(machine.onEvent(DeviceEvent.appHidden), PauseReason.appHidden);
      expect(machine.onEvent(DeviceEvent.focusLost), PauseReason.otherAppAudio);
      expect(machine.onEvent(DeviceEvent.callStarted), PauseReason.phoneCall);
    });

    test('a repeat of the same interruption is not news', () {
      machine.onEvent(DeviceEvent.appHidden);
      expect(machine.onEvent(DeviceEvent.appHidden), isNull);
      machine.onEvent(DeviceEvent.focusLost);
      expect(machine.onEvent(DeviceEvent.focusLost), isNull);
      machine.onEvent(DeviceEvent.callStarted);
      expect(machine.onEvent(DeviceEvent.callStarted), isNull);
    });

    test('ending an interruption never asks to resume', () {
      machine
        ..onEvent(DeviceEvent.appHidden)
        ..onEvent(DeviceEvent.focusLost)
        ..onEvent(DeviceEvent.callStarted);
      expect(machine.onEvent(DeviceEvent.appShown), isNull);
      expect(machine.onEvent(DeviceEvent.focusGained), isNull);
      expect(machine.onEvent(DeviceEvent.callEnded), isNull);
      expect(machine.current, isNull);
    });

    test('a call outranks everything and blocks Resume until it ends', () {
      machine
        ..onEvent(DeviceEvent.focusLost)
        ..onEvent(DeviceEvent.callStarted);
      expect(machine.current, PauseReason.phoneCall);
      expect(machine.inCall, isTrue);
      expect(machine.canResume, isFalse);
      machine.onEvent(DeviceEvent.callEnded);
      // The call took the audio and gave it back: nothing else to wait for
      // (resuming asks for the audio anyway, which settles any doubt).
      expect(machine.current, isNull);
      expect(machine.canResume, isTrue);
    });

    test('focus lost, then a call, then its end, resolves to the call', () {
      machine
        ..onEvent(DeviceEvent.focusLost)
        ..onEvent(DeviceEvent.callStarted);
      expect(machine.current, PauseReason.phoneCall);
      machine.onEvent(DeviceEvent.callEnded);
      // Nothing left to wait for; the card keeps saying "the call has ended".
      expect(machine.current, isNull);
      expect(machine.canResume, isTrue);
    });

    test('Resume waits while the app is off screen', () {
      machine.onEvent(DeviceEvent.appHidden);
      expect(machine.canResume, isFalse);
      machine.onEvent(DeviceEvent.appShown);
      expect(machine.canResume, isTrue);
    });

    test('losing the headset and gaining one are different pauses', () {
      machine.useRoute(AudioRoute.bluetooth);
      expect(
        machine.onEvent(const DeviceEvent.route(AudioRoute.builtIn)),
        PauseReason.headsetRemoved,
      );
      expect(machine.current, PauseReason.headsetRemoved);
      expect(
        machine.onEvent(const DeviceEvent.route(AudioRoute.wired)),
        PauseReason.deviceChanged,
      );
      expect(machine.route, AudioRoute.wired);
      expect(
        machine.onEvent(const DeviceEvent.route(AudioRoute.bluetooth)),
        PauseReason.deviceChanged,
      );
    });

    test('the same route again, or a route with no name, is ignored', () {
      expect(
        machine.onEvent(const DeviceEvent.route(AudioRoute.builtIn)),
        isNull,
      );
      expect(
        machine.onEvent(const DeviceEvent(DeviceEventKind.routeChanged)),
        isNull,
      );
    });

    test('resuming accepts the route; starting on one is not a change', () {
      machine.onEvent(const DeviceEvent.route(AudioRoute.wired));
      expect(machine.current, PauseReason.deviceChanged);
      machine.resumed();
      expect(machine.current, isNull);
      machine.onEvent(const DeviceEvent.route(AudioRoute.bluetooth));
      machine.useRoute(AudioRoute.bluetooth);
      expect(machine.current, isNull);
      expect(
        machine.onEvent(const DeviceEvent.route(AudioRoute.bluetooth)),
        isNull,
      );
    });
  });

  group('DeviceEvent', () {
    test('compares by kind and route', () {
      expect(
        const DeviceEvent.route(AudioRoute.wired),
        const DeviceEvent.route(AudioRoute.wired),
      );
      expect(
        const DeviceEvent.route(AudioRoute.wired).hashCode,
        const DeviceEvent.route(AudioRoute.wired).hashCode,
      );
      expect(DeviceEvent.appHidden, isNot(DeviceEvent.appShown));
      expect(DeviceEvent.appHidden.toString(), 'appHidden');
      expect(
        const DeviceEvent.route(AudioRoute.wired).toString(),
        'routeChanged(wired)',
      );
    });
  });

  group('LongSessionGuard', () {
    final t0 = DateTime(2026, 12, 6, 9);

    test('counts only time spent conversing', () {
      final guard = LongSessionGuard()..run(t0);
      expect(
        guard.level(t0.add(const Duration(minutes: 14))),
        LongSessionLevel.ok,
      );
      guard.pause(t0.add(const Duration(minutes: 14)));
      // An hour paused counts for nothing.
      final later = t0.add(const Duration(hours: 1, minutes: 14));
      expect(guard.active(later), const Duration(minutes: 14));
      guard.run(later);
      expect(
        guard.level(later.add(const Duration(minutes: 2))),
        LongSessionLevel.suggestWrapUp,
      );
      expect(
        guard.level(later.add(const Duration(minutes: 16))),
        LongSessionLevel.mustFinish,
      );
    });

    test('running twice or pausing twice changes nothing', () {
      final guard = LongSessionGuard()
        ..pause(t0)
        ..run(t0)
        ..run(t0.add(const Duration(minutes: 5)));
      expect(
        guard.active(t0.add(const Duration(minutes: 10))),
        const Duration(minutes: 10),
      );
      guard
        ..pause(t0.add(const Duration(minutes: 10)))
        ..pause(t0.add(const Duration(minutes: 20)));
      expect(
        guard.active(t0.add(const Duration(hours: 1))),
        const Duration(minutes: 10),
      );
    });
  });
}
