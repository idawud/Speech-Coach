/// What the model card says when a download is interrupted and when it can carry on.
/// Pure functions, so every case is a one-line test.
library;

import '../../engine/chat/models/chat_model_store.dart';
import '../settings/settings_providers.dart' show formatMegabytes;

/// Whether some of the model is on the phone though it is not complete: a cancelled
/// or failed download, or one the phone was restarted in the middle of.
bool hasPartialDownload(ChatModelStatus status) =>
    !status.isActive &&
    status.state != ChatDownloadState.downloaded &&
    status.receivedBytes > 0 &&
    status.totalBytes != null &&
    status.receivedBytes < status.totalBytes!;

String _kept(ChatModelStatus status) =>
    '${formatMegabytes(status.receivedBytes)} of '
    '${formatMegabytes(status.totalBytes!)}';

/// Explains the wait for Wi-Fi: it ends by itself, and mobile data is not used.
String waitingForWifiNote(ChatModelStatus status) {
  final total = status.totalBytes;
  final kept = status.receivedBytes > 0 && total != null
      ? ' ${_kept(status)} is already on the phone and is kept.'
      : '';
  return 'It carries on by itself when you connect to Wi-Fi. Nothing is '
      'downloaded over mobile data.$kept';
}

/// Said when a download stopped part-way and can be carried on, or null.
String? partialDownloadNote(ChatModelStatus status) {
  if (!hasPartialDownload(status)) return null;
  return 'Partly downloaded: ${_kept(status)}. It carries on where it '
      'stopped, so nothing is fetched twice.';
}

/// The label of the download button; [size] is the formatted model size, if known.
String downloadButtonLabel(ChatModelStatus status, String? size) {
  if (status.state == ChatDownloadState.failed) return 'Try again';
  if (hasPartialDownload(status)) return 'Resume download over Wi-Fi';
  return size == null ? 'Download over Wi-Fi' : 'Download over Wi-Fi ($size)';
}
