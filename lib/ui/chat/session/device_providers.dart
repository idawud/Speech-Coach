import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../engine/chat/device/chat_audio_session.dart';

/// The phone's audio during a conversation: Android reports focus, calls and
/// headsets; elsewhere nothing is reported and only the app lifecycle pauses.
final chatAudioSessionProvider = Provider<ChatAudioSession>(
  (ref) => platformChatAudioSession(android: !useFakes && Platform.isAndroid),
);
