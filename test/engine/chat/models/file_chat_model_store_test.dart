// The Chat model store with an in-memory server and a temporary folder.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';
import 'package:speech_coach/engine/chat/models/chat_manifest.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/engine/chat/models/file_chat_model_store.dart';

import '../../runtime/helpers/fakes.dart';

final _model = Uint8List.fromList(List.generate(5000, (i) => i % 251));
final _tokens = Uint8List.fromList(utf8.encode('<unk> 0\n'));

ChatManifest _manifest(InMemoryTransport transport) {
  final files = [
    entryFor('encode.onnx', _model),
    entryFor('tokens.txt', _tokens),
  ];
  transport.files[files[0].url] = _model;
  transport.files[files[1].url] = _tokens;
  return ChatManifest({
    ChatModelKind.asr: ChatModelManifest(model: 'm', files: files),
  });
}

void main() {
  late Directory dir;
  late InMemoryTransport transport;
  late FakeNetwork network;
  late ChatManifest manifest;
  final stores = <FileChatModelStore>[];

  FileChatModelStore store({
    Future<ChatManifest> Function()? load,
    Future<int?> Function(String path)? freeBytes,
  }) {
    final s = FileChatModelStore(
      loadManifest: load ?? () async => manifest,
      directory: () async => dir,
      transport: transport,
      network: network,
      freeBytes: freeBytes,
    );
    stores.add(s);
    return s;
  }

  Future<void> reach(
    FileChatModelStore s,
    ChatDownloadState state, [
    ChatModelKind kind = ChatModelKind.asr,
  ]) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (s.status(kind).state != state) {
      if (DateTime.now().isAfter(deadline)) {
        fail('${s.status(kind).state}, wanted $state');
      }
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('chat_models');
    transport = InMemoryTransport();
    network = FakeNetwork();
    manifest = _manifest(transport);
  });

  tearDown(() async {
    for (final s in stores) {
      await s.dispose();
    }
    stores.clear();
    dir.deleteSync(recursive: true);
  });

  test('downloads, verifies, reports progress and deletes', () async {
    final s = store();
    final states = <ChatDownloadState>[];
    s.changes.listen((c) => states.add(c.state));
    expect(s.canDownload, isTrue);
    expect(await s.modelDirectory(ChatModelKind.asr), isNull);
    expect(transport.requests, isEmpty, reason: 'nothing until asked');
    expect(
      s.status(ChatModelKind.asr).totalBytes,
      _model.length + _tokens.length,
    );

    await s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.downloaded);
    expect(states, contains(ChatDownloadState.downloading));
    expect(states.last, ChatDownloadState.downloaded);
    final folder = (await s.modelDirectory(ChatModelKind.asr))!;
    expect(File('${folder.path}/encode.onnx').readAsBytesSync(), _model);
    expect(File('${folder.path}/tokens.txt').readAsBytesSync(), _tokens);

    // A later launch finds it without the network.
    final requests = transport.requests.length;
    final again = store();
    expect(await again.modelDirectory(ChatModelKind.asr), isNotNull);
    expect(again.status(ChatModelKind.asr).state, ChatDownloadState.downloaded);
    expect(transport.requests, hasLength(requests));

    await s.delete(ChatModelKind.asr);
    await reach(s, ChatDownloadState.notDownloaded);
    expect(folder.existsSync(), isFalse);
    expect(await s.modelDirectory(ChatModelKind.asr), isNull);
  });

  test('waits for Wi-Fi unless told not to, and can be cancelled', () async {
    network.unmetered = false;
    final s = store();
    final done = s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.waitingForWifi);
    expect(s.status(ChatModelKind.asr).isActive, isTrue);
    expect(transport.requests, isEmpty);
    await s.cancel(ChatModelKind.asr);
    await done; // completes normally
    await reach(s, ChatDownloadState.notDownloaded);

    final second = s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.waitingForWifi);
    network.set(true);
    await second;
    await reach(s, ChatDownloadState.downloaded);
  });

  test('downloads on mobile data when allowed to', () async {
    network.unmetered = false;
    final s = store();
    await s.download(ChatModelKind.asr, requireWifi: false);
    await reach(s, ChatDownloadState.downloaded);
  });

  test('says plainly why a download failed, and can try again', () async {
    final good = Map.of(transport.files);
    transport.files.clear();
    final s = store();
    await s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.failed);
    expect(
      s.status(ChatModelKind.asr).error,
      'the file is not on the server yet',
    );

    transport.files.addAll(good);
    transport.tamper = (bytes) =>
        Uint8List.fromList([for (final b in bytes) (b + 1) % 256]);
    await s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.failed);
    expect(s.status(ChatModelKind.asr).error, 'a file was damaged on the way');

    transport.tamper = null;
    for (final (thrown, words) in [
      (const SocketException('down'), 'there was no connection'),
      (const FileSystemException('full'), 'something went wrong on the way'),
    ]) {
      transport.beforeChunk = (_) => throw thrown;
      await s.download(ChatModelKind.asr);
      await reach(s, ChatDownloadState.failed);
      expect(s.status(ChatModelKind.asr).error, words);
    }

    transport.beforeChunk = null;
    await s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.downloaded);
  });

  test('does not start without room for the whole model', () async {
    var free = FileChatModelStore.spareBytes;
    final asked = <bool>[];
    final s = store(
      freeBytes: (path) async {
        asked.add(Directory(path).existsSync());
        return free;
      },
    );
    await s.download(ChatModelKind.asr);
    final status = s.status(ChatModelKind.asr);
    expect(status.state, ChatDownloadState.failed);
    expect(
      status.error,
      'there is not enough space on this phone (about 51 MB must be free)',
    );
    expect(transport.requests, isEmpty);
    expect(asked, [true], reason: 'asked about a folder that exists');

    free += _model.length + _tokens.length;
    await s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.downloaded);
    expect(s.status(ChatModelKind.asr).error, isNull);

    // Already here: no room is needed.
    free = 0;
    await s.download(ChatModelKind.asr);
    expect(s.status(ChatModelKind.asr).state, ChatDownloadState.downloaded);
  });

  test('says when the phone filled up part-way', () async {
    const full = FileSystemException(
      'write failed',
      'x',
      OSError('No space left on device', 28),
    );
    transport.beforeChunk = (_) => throw full;
    final s = store();
    await s.download(ChatModelKind.asr);
    await reach(s, ChatDownloadState.failed);
    expect(
      s.status(ChatModelKind.asr).error,
      'there is not enough space on this phone',
    );

    // Room at the start, none once it has failed for whatever reason.
    var calls = 0;
    final other = store(freeBytes: (_) async => calls++ == 0 ? 1 << 40 : 0);
    transport.beforeChunk = (_) => throw const SocketException('x');
    await other.download(ChatModelKind.asr);
    await reach(other, ChatDownloadState.failed);
    expect(other.status(ChatModelKind.asr).error, contains('not enough space'));
  });

  test('reports a phone that cannot store the model', () async {
    final noRoom = store(freeBytes: (_) async => throw osFailure(28));
    await noRoom.download(ChatModelKind.asr);
    expect(
      noRoom.status(ChatModelKind.asr).error,
      contains('not enough space'),
    );

    final broken = store(freeBytes: (_) async => throw osFailure(5));
    await expectLater(
      broken.download(ChatModelKind.asr),
      throwsA(isA<ChatModelException>()),
    );
  });

  test('has nothing to download for a kind without files', () async {
    final s = store();
    await expectLater(
      s.download(ChatModelKind.llm),
      throwsA(isA<ChatModelException>()),
    );
    await s.cancel(ChatModelKind.llm);
    await s.delete(ChatModelKind.llm);
    expect(await s.modelDirectory(ChatModelKind.llm), isNull);
    expect(s.status(ChatModelKind.llm).state, ChatDownloadState.notDownloaded);
    expect(s.status(ChatModelKind.llm).totalBytes, isNull);
  });

  test('survives a missing manifest', () async {
    final s = store(load: () async => throw const FormatException('gone'));
    await expectLater(
      s.download(ChatModelKind.asr),
      throwsA(isA<ChatModelException>()),
    );
    expect(await s.modelDirectory(ChatModelKind.asr), isNull);
  });

  test('refuses to download once disposed', () async {
    final s = store();
    await s.dispose();
    await s.dispose();
    await expectLater(
      s.download(ChatModelKind.asr),
      throwsA(isA<ChatModelException>()),
    );
  });

  test('the app store reads the bundled manifest', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bundle = _Bundle(File(chatManifestAsset).readAsStringSync());
    // No path_provider on the host, so nothing else becomes available.
    final s = FileChatModelStore.platform(bundle: bundle);
    expect(await s.modelDirectory(ChatModelKind.asr), isNull);
    expect(bundle.asked, [chatManifestAsset]);
    await s.dispose();
  });
}

FileSystemException osFailure(int errno) =>
    FileSystemException('failed', 'x', OSError('error', errno));

class _Bundle extends CachingAssetBundle {
  _Bundle(this.text);

  final String text;
  final asked = <String>[];

  @override
  Future<ByteData> load(String key) async {
    asked.add(key);
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(text)));
  }
}
