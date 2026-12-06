import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/ui/chat/session/session_registry.dart';

void main() {
  test('a conversation that never stops does not hold deletion up', () async {
    final registry = ChatSessionRegistry();
    final stuck = Completer<void>();
    var stopped = false;
    registry
      ..register(() => stuck.future)
      ..register(() async => stopped = true);
    await registry.stopAll(timeout: const Duration(milliseconds: 20));
    expect(stopped, isTrue);
  });

  test(
    'a registration can be removed, and a failing stop is survived',
    () async {
      final registry = ChatSessionRegistry();
      var calls = 0;
      final remove = registry.register(() async => calls++);
      registry.register(() async => throw StateError('boom'));
      remove();
      await registry.stopAll();
      expect(calls, 0);
    },
  );
}
