// Finding the downloaded conversation model on disk.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/llm/llm_model_files.dart';
import 'package:speech_coach/engine/chat/models/chat_manifest.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/file_chat_model_store.dart';

import '../../runtime/helpers/fakes.dart';

final _gguf = Uint8List.fromList(List.generate(3000, (i) => i % 241));
final _licence = Uint8List.fromList('Apache'.codeUnits);

void main() {
  late Directory dir;
  late InMemoryTransport transport;
  FileChatModelStore? store;

  FileChatModelStore make(List<(String, Uint8List)> files) {
    final entries = [for (final (n, d) in files) entryFor(n, d)];
    for (final (i, e) in entries.indexed) {
      transport.files[e.url] = files[i].$2;
    }
    return store = FileChatModelStore(
      loadManifest: () async => ChatManifest({
        ChatModelKind.llm: ChatModelManifest(model: llmModelId, files: entries),
      }),
      directory: () async => dir,
      transport: transport,
      network: FakeNetwork(),
    );
  }

  Future<void> downloaded(FileChatModelStore s) async {
    await s.download(ChatModelKind.llm);
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (s.status(ChatModelKind.llm).state != ChatDownloadState.downloaded) {
      if (DateTime.now().isAfter(deadline)) fail('not downloaded');
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('chat_llm');
    transport = InMemoryTransport();
  });

  tearDown(() async {
    await store?.dispose();
    store = null;
    dir.deleteSync(recursive: true);
  });

  test('is the .gguf file once the model is complete', () async {
    final s = make([('m.gguf', _gguf), ('LICENSE', _licence)]);
    expect(await locateLlmModel(s), isNull);
    await downloaded(s);
    final path = await locateLlmModel(s);
    expect(path, endsWith('m.gguf'));
    expect(File(path!).readAsBytesSync(), _gguf);
  });

  test('is nothing when the model has no .gguf file', () async {
    final s = make([('LICENSE', _licence)]);
    await downloaded(s);
    expect(await locateLlmModel(s), isNull);
  });
}
