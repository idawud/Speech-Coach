import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/models/free_space.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  void answer(Future<Object?> Function(MethodCall call)? handler) => binding
      .defaultBinaryMessenger
      .setMockMethodCallHandler(storageChannel, handler);

  tearDown(() => answer(null));

  test('asks the platform, and says nothing when it cannot', () async {
    answer((call) async {
      expect(call.method, 'freeBytes');
      expect(call.arguments, '/models');
      return 1234;
    });
    expect(await platformFreeBytes('/models'), 1234);

    answer((_) async => throw PlatformException(code: 'statfs'));
    expect(await platformFreeBytes('/models'), isNull);

    answer(null);
    expect(await platformFreeBytes('/models'), isNull);
  });
}
