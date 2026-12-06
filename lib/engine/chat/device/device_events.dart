/// What can happen to the phone's audio while a conversation is open. Pure Dart: the
/// thin native side only reports these, and [InterruptionMachine] decides what they
/// mean for the conversation.
library;

/// Where sound goes: the phone itself, or something plugged in or paired.
enum AudioRoute {
  /// The phone's own speaker and microphones.
  builtIn,

  /// Wired or USB headphones or headset.
  wired,

  /// A Bluetooth headset, earbuds, hearing aid or speaker.
  bluetooth,
}

/// The kinds of [DeviceEvent].
enum DeviceEventKind {
  /// The app left the screen (home button, screen lock, another app on top).
  appHidden,

  /// The app is on screen again.
  appShown,

  /// Another app took the audio (a call, music, an alarm, a video).
  focusLost,

  /// The audio is free again. Never resumes anything by itself.
  focusGained,

  /// A phone or video call started or is ringing.
  callStarted,

  /// The call is over.
  callEnded,

  /// Headphones or a Bluetooth device were connected or disconnected; see
  /// [DeviceEvent.route].
  routeChanged,
}

/// One thing that happened, as the platform or the app lifecycle reports it.
class DeviceEvent {
  /// Creates an event.
  const DeviceEvent(this.kind, {this.route});

  /// The app left the screen.
  static const DeviceEvent appHidden = DeviceEvent(DeviceEventKind.appHidden);

  /// The app is on screen again.
  static const DeviceEvent appShown = DeviceEvent(DeviceEventKind.appShown);

  /// Another app took the audio.
  static const DeviceEvent focusLost = DeviceEvent(DeviceEventKind.focusLost);

  /// The audio is free again.
  static const DeviceEvent focusGained = DeviceEvent(
    DeviceEventKind.focusGained,
  );

  /// A call started.
  static const DeviceEvent callStarted = DeviceEvent(
    DeviceEventKind.callStarted,
  );

  /// A call ended.
  static const DeviceEvent callEnded = DeviceEvent(DeviceEventKind.callEnded);

  /// The output moved to [route].
  const DeviceEvent.route(AudioRoute this.route)
    : kind = DeviceEventKind.routeChanged;

  /// What happened.
  final DeviceEventKind kind;

  /// The route now in use, for [DeviceEventKind.routeChanged].
  final AudioRoute? route;

  @override
  bool operator ==(Object other) =>
      other is DeviceEvent && other.kind == kind && other.route == route;

  @override
  int get hashCode => Object.hash(kind, route);

  @override
  String toString() =>
      route == null ? kind.name : '${kind.name}(${route!.name})';
}

/// Why a conversation is paused.
enum PauseReason {
  /// The app left the screen.
  appHidden,

  /// Another app is using the audio.
  otherAppAudio,

  /// A call is going on.
  phoneCall,

  /// Headphones or a Bluetooth device were disconnected.
  headsetRemoved,

  /// A headset or Bluetooth device was connected, or one replaced another.
  deviceChanged,
}
