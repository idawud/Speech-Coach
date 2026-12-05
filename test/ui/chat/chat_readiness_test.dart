import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/ui/chat/chat_readiness.dart';
import 'package:speech_coach/ui/chat/chat_ui_providers.dart';

ChatReadiness _ready({
  bool? speechAvailable = true,
  ChatDownloadState speechState = ChatDownloadState.downloaded,
  bool canDownload = true,
  bool partnerAvailable = true,
  PartnerSupport support = PartnerSupport.recommended,
  bool topicChosen = true,
}) => readiness(
  speechAvailable: speechAvailable,
  speechState: speechState,
  canDownload: canDownload,
  partnerAvailable: partnerAvailable,
  support: support,
  topicChosen: topicChosen,
);

void main() {
  test('everything in place', () {
    final r = _ready();
    expect(r.canStart, isTrue);
    expect(r.reason, isNull);
    expect(r.mode, ChatMode.llm);
  });

  test('guided mode without the partner model', () {
    for (final r in [
      _ready(partnerAvailable: false),
      _ready(support: PartnerSupport.notAvailable),
    ]) {
      expect(r.mode, ChatMode.scripted);
      expect(r.canStart, isTrue);
    }
    expect(_ready(support: PartnerSupport.maySlow).mode, ChatMode.llm);
  });

  for (final (name, r, words) in [
    ('still checking', _ready(speechAvailable: null), 'Checking'),
    (
      'downloading',
      _ready(
        speechAvailable: false,
        speechState: ChatDownloadState.downloading,
      ),
      'finish downloading',
    ),
    (
      'waiting for Wi-Fi',
      _ready(
        speechAvailable: false,
        speechState: ChatDownloadState.waitingForWifi,
      ),
      'waiting for Wi-Fi',
    ),
    (
      'not downloaded',
      _ready(
        speechAvailable: false,
        speechState: ChatDownloadState.notDownloaded,
      ),
      'Download the speech model',
    ),
    (
      'failed',
      _ready(speechAvailable: false, speechState: ChatDownloadState.failed),
      'Download the speech model',
    ),
    (
      'no way to download',
      _ready(
        speechAvailable: false,
        speechState: ChatDownloadState.notDownloaded,
        canDownload: false,
      ),
      'no speech model',
    ),
    ('no topic', _ready(topicChosen: false), 'Type your topic'),
  ]) {
    test('Start is disabled while $name', () {
      expect(r.canStart, isFalse);
      expect(r.reason, contains(words));
    });
  }
}
