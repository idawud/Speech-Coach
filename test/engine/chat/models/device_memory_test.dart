import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/models/device_memory.dart';
import 'package:speech_coach/engine/chat/models/free_space.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void answer(Future<Object?> Function(MethodCall call)? handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(storageChannel, handler);

  tearDown(() => answer(null));

  test('asks the platform and reports MiB', () async {
    String? asked;
    answer((call) async {
      asked = call.method;
      return 12 * 1024 * 1024 * 1024 * 98 ~/ 100;
    });
    expect(await platformTotalRamMb(), 12 * 1024 * 98 ~/ 100);
    expect(asked, 'totalMemory');
  });

  test('asks the platform for the instruction set', () async {
    String? asked;
    answer((call) async {
      asked = call.method;
      return 'arm64-v8a';
    });
    expect(await platformPrimaryAbi(), 'arm64-v8a');
    expect(asked, 'primaryAbi');
    answer(null);
    expect(await platformPrimaryAbi(), isNull);
    answer((call) async => throw PlatformException(code: 'x'));
    expect(await platformPrimaryAbi(), isNull);
  });

  test('is null when the platform has no answer', () async {
    answer(null);
    expect(await platformTotalRamMb(), isNull);
    answer((call) async => null);
    expect(await platformTotalRamMb(), isNull);
  });

  test('is null when the platform fails', () async {
    answer((call) async => throw PlatformException(code: 'x'));
    expect(await platformTotalRamMb(), isNull);
  });
}
