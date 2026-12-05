/// Stand-ins for the models that are not built yet: they report that they cannot be
/// used, so the app never pretends to listen or to answer. Pure Dart.
library;

import '../../core/models/audio_clip.dart';
import '../../core/models/segment.dart';
import 'asr/speech_transcriber.dart';
import 'chat_errors.dart';
import 'llm/conversation_model.dart';

const _noSpeech = ChatModelException(
  'This version of the app has no speech recognition model.',
);
const _noPartner = ChatModelException(
  'This version of the app has no conversation model.',
);

/// No speech recognition (until task T7 of docs/chat-plan.md).
class UnavailableSpeechTranscriber implements SpeechTranscriber {
  /// Creates the stand-in.
  const UnavailableSpeechTranscriber();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<void> load() => Future.error(_noSpeech);

  @override
  TranscriptionSession startSession() => throw _noSpeech;

  @override
  Future<Transcript> transcribeClip(AudioClip clip, List<Segment> regions) =>
      Future.error(_noSpeech);

  @override
  Future<void> unload() async {}

  @override
  Future<void> dispose() async {}
}

/// No conversation model (until task T11).
class UnavailableConversationModel implements ConversationModel {
  /// Creates the stand-in.
  const UnavailableConversationModel();

  @override
  String get id => 'none';

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<void> load() => Future.error(_noPartner);

  @override
  Stream<String> reply(ConversationContext ctx) => Stream.error(_noPartner);

  @override
  Future<void> unload() async {}

  @override
  Future<void> dispose() async {}
}
