/// Chat's own recorder: the app's recorder writing into the Chat clip folder.
library;

import 'package:record/record.dart' as rec;

import '../audio/audio.dart';
import 'chat_clips.dart';

/// A [CoachAudioRecorder] whose files go to [clips]. The seams default to the
/// phone's microphone, permissions and voice detector. With [handlesFocus] the
/// conversation watches audio focus itself (`ChatAudioSession`), so the microphone
/// plug-in is told not to.
CoachAudioRecorder createChatRecorder(
  ChatClips clips, {
  bool handlesFocus = false,
  MicSource? mic,
  MicPermissions? permissions,
  Future<VadBackend> Function() loadVad = loadBundledVad,
}) => CoachAudioRecorder(
  mic:
      mic ??
      RecordMicSource.interrupted(
        handlesFocus
            ? rec.AudioInterruptionMode.none
            : rec.AudioInterruptionMode.pause,
      ),
  permissions: permissions ?? PermissionHandlerMicPermissions(),
  recordingsDirectory: clips.create,
  loadVad: loadVad,
);
