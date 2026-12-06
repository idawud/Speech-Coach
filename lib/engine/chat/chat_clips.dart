/// Where Chat's short-lived recordings go: a folder of their own, so that whatever a
/// crash or a killed app leaves behind can be removed without touching the Read
/// recordings.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// The Chat clip folder.
class ChatClips {
  /// Uses the folder [directory] returns.
  const ChatClips(Future<Directory> Function() this._directory);

  /// No folder: nothing is ever written (fakes).
  const ChatClips.none() : _directory = null;

  /// `<app support>/chat_clips`.
  factory ChatClips.platform() => ChatClips(() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}/chat_clips');
  });

  final Future<Directory> Function()? _directory;

  /// The folder, created if needed.
  Future<Directory> create() async {
    final directory = _directory;
    if (directory == null) throw StateError('No Chat clip folder');
    return (await directory()).create(recursive: true);
  }

  /// Deletes everything in the folder. Only call it when Chat is not recording.
  Future<void> clear() async {
    final directory = _directory;
    if (directory == null) return;
    final folder = await directory();
    if (!await folder.exists()) return;
    await for (final entry in folder.list(followLinks: false)) {
      await entry.delete(recursive: true);
    }
  }

  /// [clear], logging instead of throwing: it is tried again next time.
  Future<void> tryClear() async {
    try {
      await clear();
    } catch (e) {
      // Never throws, whatever went wrong (also errors from a failing folder).
      debugPrint('Chat: old clips not removed ($e).');
    }
  }
}
