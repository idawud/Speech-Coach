/// The phone's audio, as a conversation needs it: the audio focus, whether a call is
/// on, and where the sound goes. The native side (`AudioSessionBridge.kt`) is thin;
/// what the events mean is decided in Dart ([InterruptionMachine]).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'device_events.dart';

/// Audio focus, call state and routes for one conversation.
abstract interface class ChatAudioSession {
  /// Whether this session reports focus loss itself, so that the microphone plug-in
  /// must not also handle it (two handlers would pause each other).
  bool get handlesFocus;

  /// Interruptions reported by the phone. Listening starts the native watchers;
  /// cancelling stops them. Never errors.
  Stream<DeviceEvent> get events;

  /// Asks for the audio, for speaking and recording. False when another app holds it
  /// (a call, for one) and does not give it up.
  Future<bool> acquireFocus();

  /// Gives the audio back. Safe to call when it is not held.
  Future<void> releaseFocus();

  /// Whether a call (phone, video or ringing) is on. Asked before every recording.
  Future<bool> inCall();

  /// Where the sound goes now.
  Future<AudioRoute> route();
}

/// Where nothing is reported (iOS, desktop): every question has the quiet answer.
class UnsupportedChatAudioSession implements ChatAudioSession {
  /// Creates the stand-in.
  const UnsupportedChatAudioSession();

  @override
  bool get handlesFocus => false;

  @override
  Stream<DeviceEvent> get events => const Stream.empty();

  @override
  Future<bool> acquireFocus() async => true;

  @override
  Future<void> releaseFocus() async {}

  @override
  Future<bool> inCall() async => false;

  @override
  Future<AudioRoute> route() async => AudioRoute.builtIn;
}

/// Handled by `MainActivity` on Android (`AudioSessionBridge.kt`).
const MethodChannel audioSessionChannel = MethodChannel(
  'speech_coach/audio_session',
);

/// Events from `AudioSessionBridge.kt`.
const EventChannel audioSessionEvents = EventChannel(
  'speech_coach/audio_session/events',
);

/// Parses the text the native side sends, or null for anything unknown.
DeviceEvent? parseDeviceEvent(Object? raw) {
  if (raw is! String) return null;
  switch (raw) {
    case 'focusLost':
      return DeviceEvent.focusLost;
    case 'focusGained':
      return DeviceEvent.focusGained;
    case 'callStarted':
      return DeviceEvent.callStarted;
    case 'callEnded':
      return DeviceEvent.callEnded;
  }
  if (raw.startsWith('route:')) {
    final route = parseRoute(raw.substring(6));
    if (route != null) return DeviceEvent.route(route);
  }
  return null;
}

/// `builtIn`, `wired` or `bluetooth`; null for anything else.
AudioRoute? parseRoute(Object? raw) {
  for (final route in AudioRoute.values) {
    if (route.name == raw) return route;
  }
  return null;
}

/// [ChatAudioSession] over the Android platform channels. A missing or failing
/// platform answers as if nothing was wrong: the conversation then relies on the app
/// lifecycle alone, as before.
class MethodChannelChatAudioSession implements ChatAudioSession {
  /// Creates the session; the channels can be replaced in tests.
  MethodChannelChatAudioSession({
    this._method = audioSessionChannel,
    this._events = audioSessionEvents,
  });

  final MethodChannel _method;
  final EventChannel _events;
  bool _supported = true;

  @override
  bool get handlesFocus => _supported;

  Future<T?> _call<T>(String name) async {
    try {
      return await _method.invokeMethod<T>(name);
    } on MissingPluginException {
      _supported = false;
    } on PlatformException catch (e) {
      debugPrint('Chat: audio session $name failed ($e).');
    }
    return null;
  }

  @override
  Stream<DeviceEvent> get events => _events
      .receiveBroadcastStream()
      .map(parseDeviceEvent)
      .where((e) => e != null)
      .cast<DeviceEvent>()
      .handleError((Object e) => debugPrint('Chat: audio events ($e).'));

  @override
  Future<bool> acquireFocus() async =>
      await _call<bool>('acquireFocus') ?? true;

  @override
  Future<void> releaseFocus() => _call<void>('releaseFocus');

  @override
  Future<bool> inCall() async => await _call<bool>('inCall') ?? false;

  @override
  Future<AudioRoute> route() async =>
      parseRoute(await _call<String>('route')) ?? AudioRoute.builtIn;
}

/// The session for this platform.
ChatAudioSession platformChatAudioSession({required bool android}) => android
    ? MethodChannelChatAudioSession()
    : const UnsupportedChatAudioSession();
