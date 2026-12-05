/// How much room there is, asked of `MainActivity` (Android). No plug-in.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The channel `MainActivity` answers.
const MethodChannel storageChannel = MethodChannel('speech_coach/storage');

/// Bytes free where [path] (which must exist) is, or null when the platform cannot
/// say.
Future<int?> platformFreeBytes(String path) async {
  try {
    return await storageChannel.invokeMethod<int>('freeBytes', path);
  } on MissingPluginException {
    return null;
  } on PlatformException catch (e) {
    debugPrint('Chat: free space unknown ($e).');
    return null;
  }
}
