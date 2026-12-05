/// Whether a conversation can start, and how. Pure.
library;

import '../../data/chat/chat_records.dart';
import '../../engine/chat/models/chat_model_store.dart';
import 'chat_ui_providers.dart';

/// The answer of [readiness].
class ChatReadiness {
  /// Creates the answer.
  const ChatReadiness({required this.mode, this.reason});

  /// How the questions would be produced.
  final ChatMode mode;

  /// Why Start is disabled; null when it is not.
  final String? reason;

  /// Whether Start is enabled.
  bool get canStart => reason == null;
}

/// Decides whether Start is enabled.
///
/// [speechAvailable] is null while it is being checked. Without the conversation
/// model the session uses the prepared questions, so only speech recognition and a
/// topic are needed. The microphone is checked when Start is pressed.
ChatReadiness readiness({
  required bool? speechAvailable,
  required ChatDownloadState speechState,
  required bool canDownload,
  required bool partnerAvailable,
  required PartnerSupport support,
  required bool topicChosen,
}) {
  final mode = partnerAvailable && support != PartnerSupport.notAvailable
      ? ChatMode.llm
      : ChatMode.scripted;
  final String? reason;
  if (speechAvailable == null) {
    reason = 'Checking what is on this phone…';
  } else if (!speechAvailable) {
    reason = switch (speechState) {
      ChatDownloadState.downloading =>
        'Wait for the speech model to finish downloading.',
      ChatDownloadState.waitingForWifi =>
        'The speech model is waiting for Wi-Fi.',
      _ when canDownload => 'Download the speech model to start.',
      _ =>
        "Conversations can't start yet: this version of the app has no speech "
            'model.',
    };
  } else if (!topicChosen) {
    reason = 'Type your topic to start.';
  } else {
    reason = null;
  }
  return ChatReadiness(mode: mode, reason: reason);
}
