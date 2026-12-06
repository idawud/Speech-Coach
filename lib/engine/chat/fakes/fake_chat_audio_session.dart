import 'dart:async';

import '../device/chat_audio_session.dart';
import '../device/device_events.dart';

/// A [ChatAudioSession] the test drives by hand.
class FakeChatAudioSession implements ChatAudioSession {
  /// Creates the fake.
  FakeChatAudioSession({this.handlesFocus = true});

  @override
  final bool handlesFocus;

  final _events = StreamController<DeviceEvent>.broadcast(sync: true);

  /// What [acquireFocus] answers.
  bool focusAvailable = true;

  /// What [inCall] answers.
  bool callOn = false;

  /// What [route] answers.
  AudioRoute currentRoute = AudioRoute.builtIn;

  /// Times the audio was asked for.
  int acquired = 0;

  /// Times it was given back.
  int released = 0;

  /// Whether the audio is held now.
  bool held = false;

  /// Whether anyone listens to [events].
  bool get listening => _events.hasListener;

  /// Sends [event] as if the phone had.
  void emit(DeviceEvent event) => _events.add(event);

  @override
  Stream<DeviceEvent> get events => _events.stream;

  @override
  Future<bool> acquireFocus() async {
    acquired++;
    held = focusAvailable && !callOn;
    return held;
  }

  @override
  Future<void> releaseFocus() async {
    released++;
    held = false;
  }

  @override
  Future<bool> inCall() async => callOn;

  @override
  Future<AudioRoute> route() async => currentRoute;
}
