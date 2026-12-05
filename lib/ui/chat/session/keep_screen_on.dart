/// Keeps the screen on during a conversation: an answer can be longer than the
/// phone's screen timeout, and nobody is touching the screen.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Handled by `MainActivity` on Android. Nothing handles it elsewhere yet.
const MethodChannel screenChannel = MethodChannel('speech_coach/screen');

/// Turns "keep the screen on" on or off. Never throws.
Future<void> keepScreenOn(bool on) async {
  try {
    await screenChannel.invokeMethod<void>('keepOn', on);
  } on MissingPluginException {
    // Not supported here: the screen times out as usual.
  } on PlatformException catch (e) {
    debugPrint('Chat: keep screen on failed ($e).');
  }
}
