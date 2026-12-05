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
            ? SideloadTransport(() async {
                final external = await getExternalStorageDirectory();
                return Directory('${external!.path}/chat-models-v1');
              })
            : HttpModelTransport(),
        network: chatSideloadBuild
            ? const AlwaysUnmetered()
            : platformNetworkMonitor(),
      );

  final Future<ChatManifest> Function() _loadManifest;
  final Future<Directory> Function() _directory;
  final ModelTransport _transport;
  final NetworkMonitor _network;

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
      error: p.state == DownloadState.failed ? _plainError(p.error) : null,
    );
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

  /// The downloader's message, in words for the user.
  static String _plainError(String? error) {
    final text = error ?? '';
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
    try {
      await downloader.download(requireWifi: requireWifi);
    } on ModelDownloadException catch (e) {
      debugPrint('Chat: download of the ${kind.name} model ended ($e).');
    }
    // The progress stream delivers late: status() must be right on return.
    if (!_disposed) _update(kind, downloader.status);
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
