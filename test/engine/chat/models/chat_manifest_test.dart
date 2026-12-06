import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/models/chat_manifest.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';

Map<String, Object?> _file({
  String name = 'a.onnx',
  String kind = 'asr',
  String model = 'm',
  String url = 'https://models.test/a.onnx',
  String? sha256,
}) => {
  'name': name,
  'kind': kind,
  'model': model,
  'url': url,
  'sha256': sha256 ?? 'a' * 64,
  'size': 3,
};

String _manifest(List<Map<String, Object?>> files) =>
    jsonEncode({'release': 'r', 'files': files});

void main() {
  test('the committed manifest lists the speech and conversation models', () {
    final manifest = ChatManifest.parse(
      File(chatManifestAsset).readAsStringSync(),
    );
    expect(manifest.models.keys, [ChatModelKind.asr, ChatModelKind.llm]);
    final llm = manifest.models[ChatModelKind.llm]!;
    expect(llm.model, 'qwen2.5-1.5b-instruct-q4_k_m');
    expect(llm.files.map((f) => f.name), [
      'qwen2.5-1.5b-instruct-q4_k_m.gguf',
      'LICENSE',
    ]);
    expect(llm.files.first.size, 1117320736);
    for (final f in llm.files) {
      expect(
        f.url,
        endsWith('/releases/download/chat-models-v1/${llm.model}-${f.name}'),
      );
    }
    final asr = manifest.models[ChatModelKind.asr]!;
    expect(asr.model, 'moonshine-base-en-int8');
    expect(
      asr.files.map((f) => f.name),
      containsAll([
        'preprocess.onnx',
        'encode.int8.onnx',
        'uncached_decode.int8.onnx',
        'cached_decode.int8.onnx',
        'tokens.txt',
        'LICENSE',
      ]),
    );
    expect(asr.totalBytes, 286930831);
    for (final f in asr.files) {
      expect(
        f.url,
        endsWith('/releases/download/chat-models-v1/${asr.model}-${f.name}'),
      );
    }
  });

  test('groups files by kind', () {
    final manifest = ChatManifest.parse(
      _manifest([
        _file(),
        _file(name: 'b.txt'),
        _file(kind: 'llm', model: 'l', name: 'l.gguf'),
      ]),
    );
    expect(manifest.models[ChatModelKind.asr]!.files, hasLength(2));
    expect(manifest.models[ChatModelKind.llm]!.model, 'l');
    expect(manifest.models[ChatModelKind.asr]!.totalBytes, 6);
    expect(ChatManifest.empty.models, isEmpty);
  });

  test('rejects anything unexpected', () {
    for (final (what, source) in [
      ('not JSON', 'nonsense'),
      ('no files', '{}'),
      ('unknown kind', _manifest([_file(kind: 'tts')])),
      ('two models', _manifest([_file(), _file(model: 'n', name: 'b')])),
      ('a folder', _manifest([_file(name: 'x/a.onnx')])),
      ('a backslash', _manifest([_file(name: r'..\a.onnx')])),
      ('a hidden name', _manifest([_file(name: '..')])),
      ('plain HTTP', _manifest([_file(url: 'http://models.test/a')])),
      ('a bad checksum', _manifest([_file(sha256: 'abc')])),
      ('a missing field', _manifest([_file()..remove('size')])),
    ]) {
      expect(
        () => ChatManifest.parse(source),
        throwsFormatException,
        reason: what,
      );
    }
  });
}
