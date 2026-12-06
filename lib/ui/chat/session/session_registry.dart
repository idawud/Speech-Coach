import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The conversation screens that are open, so that something that deletes Chat's data
/// can stop them first: a conversation must not go on recording, or save itself
/// afterwards, over data that has just been deleted.
class ChatSessionRegistry {
  final _open = <Future<void> Function()>[];

  /// Registers a screen's stop function; the result removes it again.
  VoidCallback register(Future<void> Function() stop) {
    _open.add(stop);
    return () => _open.remove(stop);
  }

  /// Stops every open conversation and waits until each has let go of the
  /// microphone and any save in progress, for at most [timeout] each. Never
  /// throws.
  Future<void> stopAll({Duration timeout = const Duration(seconds: 10)}) async {
    for (final stop in List.of(_open)) {
      try {
        // A stuck conversation must not make deleting the data wait for ever.
        await stop().timeout(timeout);
      } on Object catch (e) {
        debugPrint('Chat: could not stop a conversation ($e).');
      }
    }
  }
}

/// The open conversations.
final chatSessionRegistryProvider = Provider<ChatSessionRegistry>(
  (ref) => ChatSessionRegistry(),
);
