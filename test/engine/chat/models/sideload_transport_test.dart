// The spike's copy-from-a-folder transport, through the real store.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/models/chat_manifest.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/file_chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/sideload_transport.dart';
import 'package:speech_coach/engine/runtime/network.dart';

import '../../runtime/helpers/fakes.dart';

void main() {
  late Directory root;
  final bytes = Uint8List.fromList(List.generate(3000, (i) => i % 200));

  setUp(() {
    root = Directory.systemTemp.createTempSync('sideload_');
    Directory('${root.path}/pushed').createSync();
  });
  tearDown(() => root.deleteSync(recursive: true));

  SideloadTransport transport() =>
      SideloadTransport(() async => Directory('${root.path}/pushed'));

  FileChatModelStore store() {
    final s = FileChatModelStore(
      loadManifest: () async => ChatManifest({
        ChatModelKind.asr: ChatModelManifest(
          model: 'm',
          files: [entryFor('encode.onnx', bytes)],
        ),
      }),
      directory: () async => Directory('${root.path}/models'),
      transport: transport(),
      network: const AlwaysUnmetered(),
    );
    addTearDown(s.dispose);
    return s;
  }

  File pushed() {
    final url = Uri.parse(entryFor('encode.onnx', bytes).url);
    return File('${root.path}/pushed/${url.pathSegments.last}');
  }

  test('copies and verifies a pushed file', () async {
    pushed().writeAsBytesSync(bytes);
    final s = store();
    await s.download(ChatModelKind.asr);
    final dir = await s.modelDirectory(ChatModelKind.asr);
    expect(File('${dir!.path}/encode.onnx').readAsBytesSync(), bytes);
  });

  test('resumes from an offset', () async {
    pushed().writeAsBytesSync(bytes);
    final response = await transport().get(
      Uri.parse('https://example.invalid/a/${pushed().uri.pathSegments.last}'),
      offset: 2990,
    );
    expect(response.resumed, isTrue);
    expect(response.contentLength, 10);
    expect(await response.body.expand((c) => c).toList(), bytes.sublist(2990));
  });

  test('a missing or wrong file is not accepted', () async {
    final missing = store();
    await missing.download(ChatModelKind.asr);
    expect(missing.status(ChatModelKind.asr).state, ChatDownloadState.failed);

    pushed().writeAsBytesSync(Uint8List(bytes.length));
    final wrong = store();
    await wrong.download(ChatModelKind.asr);
    expect(wrong.status(ChatModelKind.asr).state, ChatDownloadState.failed);
    expect(await wrong.modelDirectory(ChatModelKind.asr), isNull);
  });

  test('a normal build does not sideload', () {
    expect(chatSideloadBuild, isFalse);
  });
}
