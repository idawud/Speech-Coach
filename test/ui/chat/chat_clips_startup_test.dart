// Chat's leftover clips are removed once per launch, and only Chat's own.
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/app.dart';
import 'package:speech_coach/engine/chat/chat_clips.dart';
import 'package:speech_coach/ui/chat/chat_ui_providers.dart';

void main() {
  late Directory support;
  late Directory folder;
  late File readRecording;

  setUp(() {
    support = Directory.systemTemp.createTempSync('chat_clips_startup');
    folder = Directory('${support.path}/chat_clips')..createSync();
    File('${folder.path}/a.wav').writeAsStringSync('x');
    File('${folder.path}/sub/b.wav').createSync(recursive: true);
    readRecording = File('${support.path}/recordings/keep.wav')
      ..createSync(recursive: true);
  });

  tearDown(() => support.deleteSync(recursive: true));

  test('start-up empties Chat clips and leaves Read recordings', () async {
    final container = ProviderContainer(
      overrides: [
        chatClipsProvider.overrideWithValue(ChatClips(() async => folder)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(chatClipsStartupProvider.future);
    expect(folder.listSync(), isEmpty);
    expect(readRecording.existsSync(), isTrue);
  });

  test('a failing folder does not fail start-up', () async {
    final container = ProviderContainer(
      overrides: [
        chatClipsProvider.overrideWithValue(
          ChatClips(() async => throw StateError('no folder')),
        ),
      ],
    );
    addTearDown(container.dispose);
    await container.read(chatClipsStartupProvider.future);
    expect(readRecording.existsSync(), isTrue);
  });

  testWidgets('CoachApp clears the clips when it starts', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            chatClipsProvider.overrideWithValue(ChatClips(() async => folder)),
          ],
          child: const CoachApp(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    expect(folder.listSync(), isEmpty);
    expect(readRecording.existsSync(), isTrue);
  });
}
