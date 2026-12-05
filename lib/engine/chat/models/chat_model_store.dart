/// The optional Chat models on the phone. Pure Dart.
///
/// Phase 1 has no real store: [UnavailableChatModelStore] stands in until the
/// downloader is built (task T6 of docs/chat-plan.md).
library;

import '../chat_errors.dart';

/// Which model.
enum ChatModelKind {
  /// Speech recognition; needed for any conversation.
  asr,

  /// The conversation partner; optional.
  llm,
}

/// Where a model's download stands.
enum ChatDownloadState {
  /// Not on the phone and not downloading.
  notDownloaded,

  /// Asked for, waiting for Wi-Fi.
  waitingForWifi,

  /// Bytes are arriving.
  downloading,

  /// The last attempt failed.
  failed,

  /// On the phone.
  downloaded,
}

/// The state of one model.
class ChatModelStatus {
  /// Creates the status.
  const ChatModelStatus({
    required this.kind,
    this.state = ChatDownloadState.notDownloaded,
    this.receivedBytes = 0,
    this.totalBytes,
    this.error,
  });

  /// Which model.
  final ChatModelKind kind;

  /// Download state.
  final ChatDownloadState state;

  /// Bytes received so far.
  final int receivedBytes;

  /// Size of the model, or null when not known.
  final int? totalBytes;

  /// Why the last attempt failed.
  final String? error;

  /// Whether a download is running or waiting.
  bool get isActive =>
      state == ChatDownloadState.waitingForWifi ||
      state == ChatDownloadState.downloading;
}

/// Downloads, reports and deletes the Chat models.
abstract interface class ChatModelStore {
  /// Whether this build can download at all.
  bool get canDownload;

  /// The state of [kind] now.
  ChatModelStatus status(ChatModelKind kind);

  /// Every change of either model. Broadcast.
  Stream<ChatModelStatus> get changes;

  /// Downloads [kind], by default only over Wi-Fi.
  Future<void> download(ChatModelKind kind, {bool requireWifi = true});

  /// Stops a running or waiting download.
  Future<void> cancel(ChatModelKind kind);

  /// Removes [kind] from the phone.
  Future<void> delete(ChatModelKind kind);
}

/// The store of a build that cannot download Chat models yet: nothing is on the
/// phone and nothing pretends to arrive.
class UnavailableChatModelStore implements ChatModelStore {
  /// Creates the store.
  const UnavailableChatModelStore();

  @override
  bool get canDownload => false;

  @override
  ChatModelStatus status(ChatModelKind kind) => ChatModelStatus(kind: kind);

  @override
  Stream<ChatModelStatus> get changes => const Stream.empty();

  @override
  Future<void> download(ChatModelKind kind, {bool requireWifi = true}) =>
      Future.error(
        const ChatModelException(
          'This version of the app cannot download Chat models.',
        ),
      );

  @override
  Future<void> cancel(ChatModelKind kind) async {}

  @override
  Future<void> delete(ChatModelKind kind) async {}
}
