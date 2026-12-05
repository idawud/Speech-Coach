/// Chat's own recorder: the app's recorder writing into the Chat clip folder.
library;

import '../audio/audio.dart';
import 'chat_clips.dart';

/// A [CoachAudioRecorder] whose files go to [clips]. The seams default to the
/// phone's microphone, permissions and voice detector.
CoachAudioRecorder createChatRecorder(
  ChatClips clips, {
  MicSource? mic,
  MicPermissions? permissions,
  Future<VadBackend> Function() loadVad = loadBundledVad,
}) => CoachAudioRecorder(
  mic: mic ?? RecordMicSource(),
  permissions: permissions ?? PermissionHandlerMicPermissions(),
  recordingsDirectory: clips.create,
  loadVad: loadVad,
);
