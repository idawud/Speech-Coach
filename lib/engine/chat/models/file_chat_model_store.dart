/// The Chat models on disk and their download. The only code in Chat that uses the
/// network, and only when [FileChatModelStore.download] is called.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/contracts/errors.dart';
import '../../../core/models/enums.dart';
import '../../../core/models/model_download_progress.dart';
import '../../runtime/model_downloader.dart';
import '../../runtime/network.dart';
import '../chat_errors.dart';
import 'chat_manifest.dart';
import 'chat_model_store.dart';
import 'free_space.dart';
import 'sideload_transport.dart';

/// [ChatModelStore] over A2's [FullModelDownloader] (resume, SHA-256 check, Wi-Fi
/// wait), one folder per model kind under [directory].
class FileChatModelStore implements ChatModelStore {
  /// Creates the store. The manifest and what is on disk are read at once, without
  /// touching the network; until then every model reads as not downloaded.
  FileChatModelStore({
    required this._loadManifest,
    required this._directory,
    required this._transport,
    required this._network,
    this._freeBytes,
  }) {
    _ready = _open();
  }

  /// The app's store: the bundled manifest, `<app support>/chat_models`, HTTPS (a
  /// spike build copies from `<app external files>/chat-models-v1` instead).
  factory FileChatModelStore.platform({AssetBundle? bundle}) =>
      FileChatModelStore(
        loadManifest: () async => ChatManifest.parse(
          await (bundle ?? rootBundle).loadString(
            chatManifestAsset,
            cache: false,
          ),
        ),
        directory: () async {
          final support = await getApplicationSupportDirectory();
          return Directory('${support.path}/chat_models');
        },
        transport: chatSideloadBuild
            ? SideloadTransport(sideloadFolder)
            : HttpModelTransport(),
        network: chatSideloadBuild
            ? const AlwaysUnmetered()
            : platformNetworkMonitor(),
        freeBytes: platformFreeBytes,
      );

  final Future<ChatManifest> Function() _loadManifest;
  final Future<Directory> Function() _directory;
  final ModelTransport _transport;
  final NetworkMonitor _network;

  /// Free space at an existing path, or null when unknown.
  final Future<int?> Function(String path)? _freeBytes;

  /// Models whose download ran out of room.
  final _outOfRoom = <ChatModelKind>{};

  /// Room to leave free besides the model itself.
  static const int spareBytes = 50 * 1000 * 1000;

  final _changes = StreamController<ChatModelStatus>.broadcast();
  final _downloaders = <ChatModelKind, FullModelDownloader>{};
  final _subscriptions = <StreamSubscription<ModelDownloadProgress>>[];
  final _status = <ChatModelKind, ChatModelStatus>{};
  late final Future<void> _ready;
  bool _disposed = false;

  Future<void> _open() async {
    try {
      final manifest = await _loadManifest();
      final root = await _directory();
      for (final MapEntry(key: kind, value: model) in manifest.models.entries) {
        final downloader = FullModelDownloader(
          files: model.files,
          dir: Directory('${root.path}/${kind.name}'),
          transport: _transport,
          network: _network,
        );
        _downloaders[kind] = downloader;
        _subscriptions.add(downloader.progress.listen((p) => _update(kind, p)));
        await downloader.restore();
        _update(kind, downloader.status);
      }
    } on Object catch (e) {
      // No manifest or no storage: nothing can be downloaded, nothing is claimed.
      debugPrint('Chat: model store unavailable ($e).');
    }
  }

  void _update(ChatModelKind kind, ModelDownloadProgress p) {
    final status = ChatModelStatus(
      kind: kind,
      state: switch (p.state) {
        DownloadState.idle ||
        DownloadState.cancelled => ChatDownloadState.notDownloaded,
        DownloadState.waitingForWifi => ChatDownloadState.waitingForWifi,
        DownloadState.downloading ||
        DownloadState.verifying => ChatDownloadState.downloading,
        DownloadState.completed => ChatDownloadState.downloaded,
        DownloadState.failed => ChatDownloadState.failed,
      },
      receivedBytes: p.receivedBytes,
      totalBytes: p.totalBytes,
      error: p.state != DownloadState.failed
          ? null
          : _outOfRoom.contains(kind)
          ? _noRoom(kind)
          : _plainError(p.error),
    );
    _report(status);
  }

  /// Publishes [status] if it is news.
  void _report(ChatModelStatus status) {
    final kind = status.kind;
    final before = _status[kind];
    if (before != null &&
        before.state == status.state &&
        before.receivedBytes == status.receivedBytes &&
        before.totalBytes == status.totalBytes &&
        before.error == status.error) {
      return;
    }
    _status[kind] = status;
    if (!_changes.isClosed) _changes.add(status);
  }

  static bool _isDiskFull(String error) =>
      error.contains('errno = 28') || error.contains('No space left');

  /// How much the download of [kind] still has to write, with [spareBytes].
  int _needed(ChatModelKind kind) {
    final downloader = _downloaders[kind]!;
    return downloader.totalBytes - downloader.bytesOnDisk() + spareBytes;
  }

  String _noRoom(ChatModelKind kind) =>
      'there is not enough space on this phone (about '
      '${(_needed(kind) / 1000000).ceil()} MB must be free)';

  /// Whether the phone is known to be too full for what is left of [kind].
  Future<bool> _tooFull(ChatModelKind kind) async {
    final freeBytes = _freeBytes;
    final downloader = _downloaders[kind]!;
    if (freeBytes == null || await downloader.isComplete()) return false;
    final free = await freeBytes(downloader.dir.path);
    return free != null && free < _needed(kind);
  }

  void _reportNoRoom(ChatModelKind kind) {
    _outOfRoom.add(kind);
    _report(
      ChatModelStatus(
        kind: kind,
        state: ChatDownloadState.failed,
        receivedBytes: _downloaders[kind]!.bytesOnDisk(),
        totalBytes: _downloaders[kind]!.totalBytes,
        error: _noRoom(kind),
      ),
    );
  }

  /// The downloader's message, in words for the user.
  static String _plainError(String? error) {
    final text = error ?? '';
    if (_isDiskFull(text)) return 'there is not enough space on this phone';
    if (text.contains('HTTP 404')) return 'the file is not on the server yet';
    if (text.contains('Checksum')) return 'a file was damaged on the way';
    if (text.contains('SocketException')) return 'there was no connection';
    return 'something went wrong on the way';
  }

  @override
  bool get canDownload => true;

  @override
  ChatModelStatus status(ChatModelKind kind) =>
      _status[kind] ?? ChatModelStatus(kind: kind);

  @override
  Stream<ChatModelStatus> get changes => _changes.stream;

  /// Completes normally when the download ends, fails or is cancelled: [status]
  /// says which. Throws [ChatModelException] when there is nothing to download.
  @override
  Future<void> download(ChatModelKind kind, {bool requireWifi = true}) async {
    await _ready;
    final downloader = _downloaders[kind];
    if (downloader == null || _disposed) {
      throw const ChatModelException(
        'This version of the app has nothing to download for this.',
      );
    }
    _outOfRoom.remove(kind);
    try {
      await downloader.dir.create(recursive: true);
      // Said before starting, rather than after most of it has been fetched.
      if (await _tooFull(kind)) {
        _reportNoRoom(kind);
        return;
      }
      await downloader.download(requireWifi: requireWifi);
    } on ModelDownloadException catch (e) {
      debugPrint('Chat: download of the ${kind.name} model ended ($e).');
    } on FileSystemException catch (e) {
      debugPrint('Chat: could not store the ${kind.name} model ($e).');
      if (!_isDiskFull('$e')) {
        throw const ChatModelException(
          "The model couldn't be stored on this phone.",
        );
      }
      _reportNoRoom(kind);
      return;
    }
    if (_disposed) return;
    // A full disk part-way shows up only as a short file: ask again.
    if (downloader.status.state == DownloadState.failed &&
        await _tooFull(kind)) {
      _outOfRoom.add(kind);
    }
    // The progress stream delivers late: status() must be right on return.
    _update(kind, downloader.status);
  }

  @override
  Future<void> cancel(ChatModelKind kind) async {
    await _ready;
    await _downloaders[kind]?.cancel();
  }

  @override
  Future<void> delete(ChatModelKind kind) async {
    await _ready;
    await _downloaders[kind]?.delete();
  }

  /// The folder holding the verified files of [kind], or null when it is not
  /// (completely) on the phone.
  Future<Directory?> modelDirectory(ChatModelKind kind) async {
    await _ready;
    final downloader = _downloaders[kind];
    if (downloader == null || !await downloader.isComplete()) return null;
    return downloader.dir;
  }

  /// Stops downloads (partial files are kept) and closes [changes].
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _ready;
    for (final downloader in _downloaders.values) {
      await downloader.close();
    }
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _changes.close();
  }
}
