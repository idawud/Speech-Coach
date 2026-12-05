import 'dart:async';

import '../models/chat_model_store.dart';

/// [ChatModelStore] in memory. A download stays "downloading" until [emit] moves it
/// on.
class FakeChatModelStore implements ChatModelStore {
  /// Creates the fake with [downloaded] already on the phone.
  FakeChatModelStore({
    Set<ChatModelKind> downloaded = const {},
    this.canDownload = true,
    this.sizes = const {
      ChatModelKind.asr: 160 * 1024 * 1024,
      ChatModelKind.llm: 1120 * 1024 * 1024,
    },
  }) {
    for (final kind in ChatModelKind.values) {
      _status[kind] = ChatModelStatus(
        kind: kind,
        state: downloaded.contains(kind)
            ? ChatDownloadState.downloaded
            : ChatDownloadState.notDownloaded,
        totalBytes: sizes[kind],
      );
    }
  }

  @override
  final bool canDownload;

  /// Size per model; a missing entry is an unknown size.
  final Map<ChatModelKind, int> sizes;

  /// Every download asked for, with whether it needed Wi-Fi.
  final List<(ChatModelKind, bool)> downloads = [];

  final Map<ChatModelKind, ChatModelStatus> _status = {};
  final _changes = StreamController<ChatModelStatus>.broadcast();

  /// Moves [kind] to [state].
  void emit(
    ChatModelKind kind,
    ChatDownloadState state, {
    int receivedBytes = 0,
    String? error,
  }) {
    final status = ChatModelStatus(
      kind: kind,
      state: state,
      receivedBytes: receivedBytes,
      totalBytes: sizes[kind],
      error: error,
    );
    _status[kind] = status;
    _changes.add(status);
  }

  @override
  ChatModelStatus status(ChatModelKind kind) => _status[kind]!;

  @override
  Stream<ChatModelStatus> get changes => _changes.stream;

  @override
  Future<void> download(ChatModelKind kind, {bool requireWifi = true}) async {
    downloads.add((kind, requireWifi));
    emit(kind, ChatDownloadState.downloading);
  }

  @override
  Future<void> cancel(ChatModelKind kind) async =>
      emit(kind, ChatDownloadState.notDownloaded);

  @override
  Future<void> delete(ChatModelKind kind) async =>
      emit(kind, ChatDownloadState.notDownloaded);

  /// Closes [changes].
  Future<void> dispose() => _changes.close();
}
