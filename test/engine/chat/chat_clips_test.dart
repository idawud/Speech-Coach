// The Chat clip folder, with real files, beside the Read recordings folder.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/audio/audio.dart';
import 'package:speech_coach/engine/chat/chat_clips.dart';
import 'package:speech_coach/engine/chat/chat_recorder.dart';
import 'package:speech_coach/engine/chat/models/sideload_transport.dart';

void main() {
  late Directory support;
  late Directory folder;
  late File readRecording;
  late ChatClips clips;

  setUp(() {
    support = Directory.systemTemp.createTempSync('chat_clips_test');
    folder = Directory('${support.path}/chat_clips');
    readRecording = File('${support.path}/recordings/keep.wav')
      ..createSync(recursive: true);
    clips = ChatClips(() async => folder);
  });

  tearDown(() => support.deleteSync(recursive: true));

  test('a clip left behind is removed, and nothing else', () async {
    await clips.clear(); // no folder yet
    expect(folder.existsSync(), isFalse);

    final recorder = createChatRecorder(
      clips,
      mic: FixtureMicSource.wav(
        File('test/fixtures/audio/clean_read.wav').readAsBytesSync(),
        realTime: false,
        silenceAfter: false,
      ),
      permissions: FixedMicPermissions(),
      loadVad: () async => const EnergyVadBackend(),
    );
    await recorder.start();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final clip = File((await recorder.stop()).path);
    expect(
      clip.parent.absolute.uri,
      folder.absolute.uri,
      reason: 'Chat records into its own folder',
    );
    await recorder.dispose();
    // As after a killed app: the clip was never discarded.
    expect(clip.existsSync(), isTrue);

    await clips.tryClear();
    expect(clip.existsSync(), isFalse);
    expect(folder.listSync(), isEmpty);
    expect(readRecording.existsSync(), isTrue);
  });

  test('no folder at all does nothing', () async {
    const none = ChatClips.none();
    await none.clear();
    expect(none.create, throwsStateError);
  });

  test('a folder that cannot be reached is only logged', () async {
    final broken = ChatClips(
      () async => throw const FileSystemException('gone'),
    );
    await expectLater(broken.clear(), throwsA(isA<FileSystemException>()));
    await broken.tryClear();
  });

  test('the app makes the sideload folder', () async {
    final made = await sideloadFolder(() async => support);
    expect(made.existsSync(), isTrue);
    expect(made.path, endsWith('chat-models-v1'));
  });
}
