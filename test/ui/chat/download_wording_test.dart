import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/ui/chat/download_wording.dart';

ChatModelStatus _status(
  ChatDownloadState state, {
  int received = 0,
  int? total = 160 * 1024 * 1024,
}) => ChatModelStatus(
  kind: ChatModelKind.asr,
  state: state,
  receivedBytes: received,
  totalBytes: total,
);

void main() {
  test('a partial download is one that stopped with some bytes kept', () {
    for (final state in [
      ChatDownloadState.notDownloaded,
      ChatDownloadState.failed,
    ]) {
      expect(hasPartialDownload(_status(state, received: 1000000)), isTrue);
      expect(hasPartialDownload(_status(state)), isFalse);
    }
    expect(
      hasPartialDownload(
        _status(ChatDownloadState.downloading, received: 1000000),
      ),
      isFalse,
    );
    expect(
      hasPartialDownload(
        _status(ChatDownloadState.downloaded, received: 160 * 1024 * 1024),
      ),
      isFalse,
    );
    expect(
      hasPartialDownload(
        _status(ChatDownloadState.failed, received: 5, total: null),
      ),
      isFalse,
    );
  });

  test('the notes say what is kept and that it carries on', () {
    final partial = _status(
      ChatDownloadState.notDownloaded,
      received: 80 * 1024 * 1024,
    );
    expect(partialDownloadNote(partial), contains('80 MB of 160 MB'));
    expect(partialDownloadNote(partial), contains('carries on where it'));
    expect(
      partialDownloadNote(_status(ChatDownloadState.notDownloaded)),
      isNull,
    );

    final waiting = _status(
      ChatDownloadState.waitingForWifi,
      received: 80 * 1024 * 1024,
    );
    expect(waitingForWifiNote(waiting), contains('already on the phone'));
    final nothing = waitingForWifiNote(
      _status(ChatDownloadState.waitingForWifi),
    );
    expect(nothing, isNot(contains('already on the phone')));
    expect(nothing, contains('mobile data'));
  });

  test('the button says what pressing it does', () {
    final fresh = _status(ChatDownloadState.notDownloaded);
    expect(
      downloadButtonLabel(fresh, '160 MB'),
      'Download over Wi-Fi (160 MB)',
    );
    expect(downloadButtonLabel(fresh, null), 'Download over Wi-Fi');
    expect(
      downloadButtonLabel(
        _status(ChatDownloadState.notDownloaded, received: 5000000),
        '160 MB',
      ),
      'Resume download over Wi-Fi',
    );
    expect(
      downloadButtonLabel(_status(ChatDownloadState.failed), '160 MB'),
      'Try again',
    );
  });
}
