/// Decides what audio interruptions mean for a conversation. Pure Dart, no timers:
/// every rule is a line of [InterruptionMachine.onEvent].
///
/// Rules:
/// - Anything that takes the microphone or the speaker away pauses the conversation:
///   the app leaving the screen, another app taking the audio, a call, a headset
///   connecting or disconnecting.
/// - Nothing ever resumes it. When the cause goes away, [InterruptionMachine.canResume]
///   turns true and the user taps Resume.
/// - Resume is refused while a call is on or the app is off screen.
library;

import 'device_events.dart';

/// Tracks what is interrupting the conversation.
class InterruptionMachine {
  /// Creates the machine; [route] is where the sound goes now.
  InterruptionMachine({this._route = AudioRoute.builtIn});

  bool _hidden = false;
  bool _focusLost = false;
  bool _inCall = false;
  AudioRoute _route;

  /// The last route change, until the user resumes.
  PauseReason? _routeReason;

  /// Whether a call is on.
  bool get inCall => _inCall;

  /// The route the machine believes is in use.
  AudioRoute get route => _route;

  /// Sets where the sound goes without calling it a change (when a conversation
  /// starts or resumes on whatever is connected then).
  void useRoute(AudioRoute route) {
    _route = route;
    _routeReason = null;
  }

  /// Feeds [event]. Returns the reason the conversation should pause for when
  /// [event] is a new interruption, otherwise null. Repeated events return null.
  PauseReason? onEvent(DeviceEvent event) {
    switch (event.kind) {
      case DeviceEventKind.appHidden:
        if (_hidden) return null;
        _hidden = true;
        return PauseReason.appHidden;
      case DeviceEventKind.appShown:
        _hidden = false;
        return null;
      case DeviceEventKind.focusLost:
        if (_focusLost) return null;
        _focusLost = true;
        return PauseReason.otherAppAudio;
      case DeviceEventKind.focusGained:
        _focusLost = false;
        return null;
      case DeviceEventKind.callStarted:
        if (_inCall) return null;
        _inCall = true;
        // A call takes the audio and gives it back without telling us: whoever
        // held it before is no longer the story, so the card says "call", then
        // "the call has ended", not "another app".
        _focusLost = false;
        return PauseReason.phoneCall;
      case DeviceEventKind.callEnded:
        _inCall = false;
        return null;
      case DeviceEventKind.routeChanged:
        final next = event.route;
        if (next == null || next == _route) return null;
        // Anything but the phone itself going away is a different device.
        final reason = next == AudioRoute.builtIn
            ? PauseReason.headsetRemoved
            : PauseReason.deviceChanged;
        _route = next;
        _routeReason = reason;
        return reason;
    }
  }

  /// The reason to show now: the most serious thing still going on, or the last
  /// route change. Null when nothing is.
  PauseReason? get current {
    if (_inCall) return PauseReason.phoneCall;
    if (_routeReason != null) return _routeReason;
    if (_focusLost) return PauseReason.otherAppAudio;
    if (_hidden) return PauseReason.appHidden;
    return null;
  }

  /// Whether Resume may be offered now. Audio held by another app does not block it:
  /// asking for the audio again tells whether it is free.
  bool get canResume => !_inCall && !_hidden;

  /// The user chose to resume; the route and anything resolved are accepted.
  void resumed() => _routeReason = null;
}
