// Fakes with controllable timing for the conversation tests.
import 'dart:async';
import 'dart:typed_data';

import 'package:speech_coach/core/contracts/live_recognition.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/engine/chat/asr/speech_transcriber.dart';
import 'package:speech_coach/engine/chat/chat_errors.dart';
import 'package:speech_coach/engine/chat/fakes/fake_speech_transcriber.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/llama_conversation_model.dart';

/// A recorder with live audio that the test feeds by hand.
class LiveRecorder extends FakeAudioRecorder implements LiveAudioSource {
  LiveRecorder() : super(emitSilenceAfterLevels: false);

  final _live = StreamController<LiveAudioBlock>.broadcast(sync: true);

  /// When set, [start] waits for it.
  Completer<void>? startGate;

  /// When set, [stop] waits for it.
  Completer<void>? stopGate;

  int cancelled = 0;

  @override
  Stream<LiveAudioBlock> get liveAudio => _live.stream;

  @override
  Future<void> start() async {
    await startGate?.future;
    await super.start();
  }

  @override
  Future<AudioClip> stop() async {
    await stopGate?.future;
    return super.stop();
  }

  @override
  Future<void> cancel() async {
    if (isRecording) cancelled++;
    await super.cancel();
  }

  /// [ms] of speech or silence from the microphone.
  void hear(int ms, {bool speech = true}) {
    final chunks = (ms / 32).ceil();
    _live.add(
      LiveAudioBlock(
        Float32List(chunks * 512),
        speechProbabilities: List.filled(chunks, speech ? 0.9 : 0.1),
      ),
    );
  }
}

/// A voice whose sentences end when the test says so (or at once).
class GatedVoice extends FakeVoiceService {
  /// Whether [speak] waits for [finish].
  bool hold = false;

  Completer<void>? _speaking;

  @override
  Future<void> speak(String text, {double rate = 1.0}) async {
    await super.speak(text, rate: rate);
    if (!hold) return;
    finish();
    await (_speaking = Completer<void>()).future;
  }

  void finish() {
    final speaking = _speaking;
    _speaking = null;
    if (speaking != null && !speaking.isCompleted) speaking.complete();
  }

  @override
  Future<void> stop() async {
    await super.stop();
    finish();
  }

  /// The sentences said so far.
  List<String> get said => [for (final (text, _) in spoken) text];
}

/// A transcriber whose texts are listed in advance and whose sessions are kept.
class ListTranscriber extends FakeSpeechTranscriber {
  ListTranscriber([this.texts = const ['we should start small']]);

  /// What the answers are recognised as, in order; the last one repeats.
  List<String> texts;

  final List<FakeTranscriptionSession> sessions = [];

  /// When set, [finish] and [transcribeClip] wait for it.
  Completer<void>? gate;

  /// Whether recognition fails.
  bool failing = false;

  int unloads = 0;

  /// Whether [unload] throws (after counting).
  bool failUnload = false;

  String _next() => texts[(sessions.length - 1).clamp(0, texts.length - 1)];

  @override
  TranscriptionSession startSession() {
    final session = _GatedSession(
      this,
      texts[sessions.length.clamp(0, texts.length - 1)],
    );
    sessions.add(session);
    return session;
  }

  @override
  Future<Transcript> transcribeClip(AudioClip clip, segments) async {
    await gate?.future;
    if (failing) throw const ChatModelException('broken');
    return Transcript([
      for (final region in segments)
        TranscribedRegion(region: region, text: _next()),
    ]);
  }

  @override
  Future<void> unload() async {
    unloads++;
    if (failUnload) throw const ChatModelException('unload failed');
    await super.unload();
  }
}

class _GatedSession extends FakeTranscriptionSession {
  _GatedSession(this.owner, super.text);

  final ListTranscriber owner;

  @override
  Future<Transcript> finish() async {
    await owner.gate?.future;
    if (owner.failing) throw const ChatModelException('broken');
    return super.finish();
  }
}

/// A partner that can be slow or fail.
class StubPartner implements ConversationModel, AcceptsGuidedFallback {
  /// The prepared partner the screen handed over, if any.
  ConversationModel? guided;

  @override
  void attachGuided(ConversationModel guided) => this.guided = guided;

  bool failLoad = false;
  bool failReply = false;
  String answer = 'What would you do first?';
  Completer<void>? gate;
  int unloads = 0;

  @override
  String get id => 'stub-llm';

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<void> load() async {
    if (failLoad) throw const ChatModelException('no memory');
  }

  @override
  Stream<String> reply(ConversationContext ctx) async* {
    await gate?.future;
    if (failReply) throw const ChatModelException('stopped');
    yield answer;
  }

  @override
  Future<void> unload() async => unloads++;

  @override
  Future<void> dispose() async {}
}
