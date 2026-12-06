/// How much memory the phone has, asked of `MainActivity` (Android). No plug-in.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'free_space.dart';

/// The phone's preferred instruction set (`arm64-v8a`, `armeabi-v7a`, `x86_64`), or
/// null when the platform cannot say. The conversation model only runs on `arm64-v8a`.
Future<String?> platformPrimaryAbi() async {
  try {
    return await storageChannel.invokeMethod<String>('primaryAbi');
  } on MissingPluginException {
    return null;
  } on PlatformException catch (e) {
    debugPrint('Chat: instruction set unknown ($e).');
    return null;
  }
}

/// Total RAM in MiB (what the system reports, a little under the marketing figure: a
/// "4 GB" phone says about 3600), or null when the platform cannot say.
Future<int?> platformTotalRamMb() async {
  try {
    final bytes = await storageChannel.invokeMethod<int>('totalMemory');
    return bytes == null ? null : bytes ~/ (1024 * 1024);
  } on MissingPluginException {
    return null;
  } on PlatformException catch (e) {
    debugPrint('Chat: memory unknown ($e).');
    return null;
  }
}
