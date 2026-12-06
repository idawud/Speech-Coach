// Every phase of a conversation, on a fake clock.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/contracts/audio_recorder.dart';
import 'package:speech_coach/core/fakes/fakes.dart';
import 'package:speech_coach/core/models/enums.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/ui/chat/session/chat_session_controller.dart';

import 'session_fakes.dart';

const _questions = ['Where do we start? Be brief.', 'Why?', 'What next?'];

class _Rig {
  _Rig(
    this.async, {
    this.autoFinishMs = 3000,
    AudioRecorder? recorder,
    ConversationModel? partner,
  }) {
    this.recorder = recorder ?? live;
    final guided = ScriptedConversationModel(_questions.take(3).toList());
    final base = DateTime(2026, 12, 5, 9);
    final clock = async.getClock(base);
    controller = ChatSessionController(
      recorder: this.recorder,
      voice: voice,
      transcriber: transcriber,
      partner: partner ?? guided,
      guided: guided,
      mode: partner == null ? ChatMode.scripted : ChatMode.llm,
      topicTitle: 'Release plans',
      persona: Persona.boardMember,
      questions: questions,
      autoFinishMs: autoFinishMs,
      clock: clock.now,
    )..addListener(() => phases.add(controller.state.phase));
  }

  final FakeAsync async;
  final int questions = 2;
  final int autoFinishMs;
  final live = LiveRecorder();
  late final AudioRecorder recorder;
  final voice = GatedVoice();
  final transcriber = ListTranscriber();
  late final ChatSessionController controller;
  final phases = <ChatPhase>[];

  ChatPhase get phase => controller.state.phase;

  void run([Duration time = Duration.zero]) {
    async
      ..elapse(time)
      ..flushMicrotasks();
  }

  /// Starts and waits until the microphone is open.
  void toListening() {
    controller.start();
    run(micGuard);
    expect(phase, ChatPhase.listening);
  }

  /// Says something, taps "I've finished" and waits for the next microphone.
  void answer() {
    live.hear(1000);
    controller.finishAnswer();
    run();
    run(micGuard);
  }

  List<ChatRole> get roles => [for (final t in controller.turns) t.role];
}

void _test(String name, void Function(FakeAsync async) body) =>
    test(name, () => fakeAsync(body));

void main() {
  _test('a whole guided conversation goes through every phase', (async) {
    final rig = _Rig(async)..toListening();
    expect(rig.controller.state.question, 1);
    expect(rig.controller.state.caption, _questions[0]);
    // Sentence by sentence.
    expect(rig.voice.said, ['Where do we start?', 'Be brief.']);

    rig.run(const Duration(seconds: 2));
    rig.answer();
    expect(rig.phase, ChatPhase.listening);
    expect(rig.controller.state.question, 2);
    rig.answer();

    expect(rig.phase, ChatPhase.finished);
    expect(rig.voice.said.last, 'Thank you, that was a useful conversation.');
    expect(rig.roles, [
      ChatRole.partner,
      ChatRole.user,
      ChatRole.partner,
      ChatRole.user,
      ChatRole.partner,
    ]);
    expect(rig.controller.turns.last.text, scriptedClosingLine);
    expect(rig.controller.turns[1].text, 'we should start small');
    expect(rig.controller.turns[1].offset, micGuard);
    expect(rig.controller.turns[1].speech, isNotEmpty);
    expect(rig.controller.turns[1].duration, rig.live.clip.duration);
    expect(rig.controller.answers, 2);
    expect(rig.controller.mode, ChatMode.scripted);
    expect(rig.controller.partnerModelId, isNull);
    expect(rig.controller.endedAt, isNot(rig.controller.startedAt));
    // One recording per answer, each thrown away.
    expect(rig.live.startCount, 2);
    expect(rig.live.discarded, hasLength(2));
    expect(rig.live.isRecording, isFalse);
    expect(
      rig.phases,
      containsAllInOrder([
        ChatPhase.thinking,
        ChatPhase.partnerSpeaking,
        ChatPhase.listening,
        ChatPhase.transcribing,
        ChatPhase.finished,
      ]),
    );
    rig.controller.start();
    rig.run();
    expect(rig.live.startCount, 2);
  });

  _test('the microphone opens only after speaking, plus a guard', (async) {
    final rig = _Rig(async)..voice.hold = true;
    rig.controller.start();
    rig.run(const Duration(seconds: 30));
    expect(rig.phase, ChatPhase.partnerSpeaking);
    expect(rig.live.startCount, 0);
    expect(rig.controller.state.caption, 'Where do we start?');
    rig.voice.finish();
    rig.run(const Duration(seconds: 30));
    // The second sentence is still being said.
    expect(rig.live.startCount, 0);
    expect(rig.controller.state.caption, _questions[0]);
    rig.voice.finish();
    rig.run(micGuard - const Duration(milliseconds: 1));
    expect(rig.live.startCount, 0);
    rig.run(const Duration(milliseconds: 1));
    expect(rig.live.startCount, 1);
  });

  _test('Skip cuts the partner short and shows the whole question', (async) {
    final rig = _Rig(async)..voice.hold = true;
    rig.controller.start();
    rig.run();
    rig.controller.skip();
    rig.run(micGuard);
    expect(rig.voice.said, ['Where do we start?']);
    expect(rig.controller.state.caption, _questions[0]);
    expect(rig.phase, ChatPhase.listening);
    // Skipping does nothing once the partner is quiet.
    final stops = rig.voice.stopCount;
    rig.controller.skip();
    expect(rig.voice.stopCount, stops);
  });

  _test('trailing silence ends an answer once something was said', (async) {
    final rig = _Rig(async)..toListening();
    // Thinking before speaking is not the end of the answer.
    rig.live.hear(10000, speech: false);
    rig.run();
    expect(rig.phase, ChatPhase.listening);
    rig.live.hear(500);
    rig.live.hear(2900, speech: false);
    rig.run();
    expect(rig.controller.answers, 0);
    rig.live.hear(200, speech: false);
    rig.run();
    expect(rig.controller.answers, 1);
    expect(rig.live.discarded, hasLength(1));
  });

  _test('with auto-finish off, silence never ends an answer', (async) {
    final rig = _Rig(async, autoFinishMs: 0)..toListening();
    rig.live.hear(500);
    rig.live.hear(60000, speech: false);
    rig.run();
    expect(rig.phase, ChatPhase.listening);
  });

  _test('an answer ends after three minutes', (async) {
    final rig = _Rig(async, autoFinishMs: 0)..toListening();
    expect(rig.controller.state.secondsLeft, 180);
    rig.live.hear(1000);
    expect(rig.controller.state.level, 0);
    rig.run(const Duration(seconds: 1));
    expect(rig.controller.state.secondsLeft, 179);
    expect(rig.controller.state.level, greaterThan(0));
    expect(rig.controller.state.partial, 'we should start small');
    rig.run(const Duration(seconds: 178));
    expect(rig.phase, ChatPhase.listening);
    rig.run(const Duration(seconds: 1));
    expect(rig.controller.answers, 1);
  });

  _test('without live audio the whole clip is recognised', (async) {
    final recorder = FakeAudioRecorder();
    final rig = _Rig(async, recorder: recorder)..toListening();
    // The fake's own end-of-speech signal, after about a second.
    rig.run(const Duration(milliseconds: 1100));
    expect(rig.controller.answers, 1);
    expect(rig.controller.turns[1].text, 'we should start small');
    expect(recorder.discarded, hasLength(1));
    expect(rig.transcriber.sessions.single.cancelled, isTrue);
  });

  _test('nothing recognised: asks again without counting it', (async) {
    final rig = _Rig(async);
    rig.transcriber.texts = ['', '', 'we should'];
    rig.toListening();
    rig.answer();
    expect(rig.voice.said, contains("Sorry, I didn't catch that."));
    expect(rig.controller.state.missed, 1);
    expect(rig.controller.state.question, 1);
    expect(rig.controller.answers, 0);
    rig.answer();
    expect(rig.controller.state.missed, 2);
    rig.answer();
    expect(rig.controller.state.missed, 0);
    expect(rig.controller.answers, 1);
    expect(rig.controller.turns, hasLength(3));
    expect(rig.live.discarded, hasLength(3));
  });

  _test('pausing throws the answer away and resuming asks again', (async) {
    final rig = _Rig(async)..toListening();
    rig.live.hear(1000);
    rig.controller.pause();
    rig.run();
    expect(rig.phase, ChatPhase.paused);
    expect(rig.live.isRecording, isFalse);
    expect(rig.live.cancelled, 1);
    expect(rig.transcriber.sessions.single.cancelled, isTrue);
    expect(rig.controller.answers, 0);
    rig.controller.pause();
    rig.run(const Duration(minutes: 5));
    expect(rig.phase, ChatPhase.paused);

    final before = rig.voice.said.length;
    rig.controller.resume();
    rig.run(micGuard);
    expect(rig.voice.said.skip(before), ['Where do we start?', 'Be brief.']);
    expect(rig.phase, ChatPhase.listening);
    expect(rig.controller.turns, hasLength(1));
    rig.controller.resume();
    rig.run();
    expect(rig.live.startCount, 2);
  });

  _test('pausing while the partner speaks records nothing', (async) {
    final rig = _Rig(async)..voice.hold = true;
    rig.controller.start();
    rig.run();
    rig.controller.pause();
    rig.run(const Duration(seconds: 5));
    expect(rig.live.startCount, 0);
    expect(rig.phase, ChatPhase.paused);
  });

  _test('pausing while the microphone opens closes it again', (async) {
    final rig = _Rig(async);
    final gate = rig.live.startGate = Completer<void>();
    rig.controller.start();
    rig.run(micGuard);
    rig.controller.pause();
    rig.run();
    gate.complete();
    rig.run();
    expect(rig.live.isRecording, isFalse);
    expect(rig.live.cancelled, 1);
  });

  _test('pausing while stopping or recognising still deletes the clip', (
    async,
  ) {
    final rig = _Rig(async)..toListening();
    final stopping = rig.live.stopGate = Completer<void>();
    rig.live.hear(1000);
    rig.controller.finishAnswer();
    rig.run();
    rig.controller.pause();
    rig.run();
    stopping.complete();
    rig.run();
    expect(rig.live.discarded, hasLength(1));
    expect(rig.controller.answers, 0);

    rig.live.stopGate = null;
    rig.transcriber.gate = Completer<void>();
    rig.controller.resume();
    rig.run(micGuard);
    rig.live.hear(1000);
    rig.controller.finishAnswer();
    rig.run();
    expect(rig.phase, ChatPhase.transcribing);
    rig.controller.pause();
    rig.run();
    expect(rig.live.discarded, hasLength(2));
    expect(rig.controller.answers, 0);
    expect(rig.transcriber.sessions.last.cancelled, isTrue);
  });

  _test('ending keeps the answers and drops the open question', (async) {
    final rig = _Rig(async)..toListening();
    rig.answer();
    rig.live.hear(500);
    rig.controller.end();
    rig.run();
    expect(rig.phase, ChatPhase.finished);
    expect(rig.roles, [ChatRole.partner, ChatRole.user]);
    expect(rig.live.isRecording, isFalse);
  });

  _test('abandoning and disposing stop the microphone', (async) {
    final rig = _Rig(async)..toListening();
    rig.controller.dispose();
    rig.run();
    expect(rig.live.isRecording, isFalse);
    expect(rig.live.cancelled, 1);
    expect(rig.transcriber.unloads, 1);
    rig.controller.dispose();
    rig.run(const Duration(minutes: 5));
    expect(rig.live.startCount, 1);
  });

  ChatSessionController follower(_Rig rig) => ChatSessionController(
    recorder: rig.live,
    voice: rig.voice,
    transcriber: rig.transcriber,
    partner: StubPartner(),
    guided: StubPartner(),
    mode: ChatMode.llm,
    topicTitle: 'x',
    persona: Persona.curiousColleague,
    questions: 1,
    autoFinishMs: 0,
  );

  _test('leaving then starting again keeps the models loaded', (async) {
    final rig = _Rig(async)..toListening();
    // The old one is still closing down when the next is made.
    rig.controller.dispose();
    final next = follower(rig)..start();
    rig.run(micGuard);
    expect(rig.transcriber.unloads, 0);
    expect(next.state.phase, ChatPhase.listening);
    next.dispose();
    rig.run();
    expect(rig.transcriber.unloads, 1);
  });

  _test('a model that will not unload does not keep the other loaded', (async) {
    final partner = StubPartner();
    final rig = _Rig(async, partner: partner)
      ..transcriber.failUnload = true
      ..toListening();
    rig.controller.dispose();
    rig.run();
    expect(rig.transcriber.unloads, 1);
    expect(partner.unloads, 1);
    // And both were let go of, so the next controller holds them afresh.
    final next = follower(rig)..start();
    rig.run(micGuard);
    next.dispose();
    rig.run();
    expect(rig.transcriber.unloads, 2);
  });

  _test('old clips are removed before anything starts', (async) {
    final done = Completer<void>();
    final rig = _Rig(async);
    var calls = 0;
    final controller = ChatSessionController(
      recorder: rig.live,
      voice: rig.voice,
      transcriber: rig.transcriber,
      partner: StubPartner(),
      guided: StubPartner(),
      mode: ChatMode.llm,
      topicTitle: 'x',
      persona: Persona.curiousColleague,
      questions: 1,
      autoFinishMs: 0,
      prepare: () {
        calls++;
        return done.future;
      },
    )..start();
    rig.run(const Duration(seconds: 5));
    expect(calls, 1);
    expect(rig.voice.said, isEmpty);
    expect(rig.live.startCount, 0);
    done.complete();
    rig.run(micGuard);
    expect(rig.live.startCount, 1);
    controller
      ..pause()
      ..resume();
    rig.run(micGuard);
    expect(calls, 1);
  });

  _test('the voice is stopped before the microphone opens', (async) {
    final rig = _Rig(async);
    final voice = _SlowStopVoice();
    ChatSessionController(
      recorder: rig.live,
      voice: voice,
      transcriber: rig.transcriber,
      partner: StubPartner(),
      guided: StubPartner(),
      mode: ChatMode.llm,
      topicTitle: 'x',
      persona: Persona.curiousColleague,
      questions: 1,
      autoFinishMs: 0,
    ).start();
    // speak() has returned, as it does when it gives up waiting, but the voice
    // may still be talking.
    rig.run(const Duration(minutes: 1));
    expect(voice.stopped.isCompleted, isFalse);
    expect(voice.stops, greaterThan(0));
    expect(rig.live.startCount, 0);
    voice.stopped.complete();
    rig.run(micGuard);
    expect(rig.live.startCount, 1);
  });

  _test('speech recognition that will not load is an error', (async) {
    final rig = _Rig(async)..transcriber.available = false;
    rig.controller.start();
    rig.run();
    expect(rig.phase, ChatPhase.error);
    expect(rig.controller.state.error, ChatSessionError.speech);
    expect(rig.controller.state.canUseGuided, isFalse);
    expect(rig.voice.said, isEmpty);
    rig.controller
      ..continueGuided()
      ..pause();
    rig.run();
    expect(rig.phase, ChatPhase.error);
  });

  _test('speech recognition that fails on an answer is an error', (async) {
    final rig = _Rig(async)..toListening();
    rig.transcriber.failing = true;
    rig.live.hear(1000);
    rig.controller.finishAnswer();
    rig.run();
    expect(rig.controller.state.error, ChatSessionError.speech);
    expect(rig.live.discarded, hasLength(1));
  });

  _test('a refused microphone is an error', (async) {
    final rig = _Rig(async)..live.permission = MicPermission.denied;
    rig.controller.start();
    rig.run(micGuard);
    expect(rig.controller.state.error, ChatSessionError.microphone);
  });

  _test('a recorder failure is an error', (async) {
    final rig = _Rig(async);
    rig.live.start();
    rig.run();
    rig.controller.start();
    rig.run(micGuard);
    expect(rig.controller.state.error, ChatSessionError.recording);
  });

  _test('the model partner: thinking, then its reply', (async) {
    final partner = StubPartner()..gate = Completer<void>();
    final rig = _Rig(async, partner: partner);
    rig.controller.start();
    rig.run(const Duration(seconds: 3));
    expect(rig.phase, ChatPhase.thinking);
    partner.gate!.complete();
    rig.run(micGuard);
    expect(rig.voice.said, ['What would you do first?']);
    expect(rig.controller.partnerModelId, 'stub-llm');
  });

  _test('pausing while thinking leaves nothing half done', (async) {
    final partner = StubPartner()..gate = Completer<void>();
    final rig = _Rig(async, partner: partner);
    rig.controller.start();
    rig.run();
    rig.controller.pause();
    rig.run();
    expect(rig.controller.turns, isEmpty);
    partner.gate!.complete();
    rig.controller.resume();
    rig.run(micGuard);
    expect(rig.controller.turns, hasLength(1));
    expect(rig.phase, ChatPhase.listening);
  });

  for (final (name, break_) in [
    ('does not load', (StubPartner p) => p.failLoad = true),
    ('fails', (StubPartner p) => p.failReply = true),
    ('says nothing', (StubPartner p) => p.answer = '  '),
  ]) {
    _test('a partner that $name offers the prepared questions', (async) {
      final partner = StubPartner();
      break_(partner);
      final rig = _Rig(async, partner: partner);
      rig.controller.start();
      rig.run();
      expect(rig.controller.state.error, ChatSessionError.partner);
      expect(rig.controller.state.canUseGuided, isTrue);
      rig.controller.continueGuided();
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.listening);
      expect(rig.controller.mode, ChatMode.scripted);
      expect(rig.controller.turns.single.text, _questions[0]);
    });
  }

  _test('a voice that fails still lets the user answer', (async) {
    final rig = _Rig(async);
    final broken = _BrokenVoice();
    final controller = ChatSessionController(
      recorder: rig.live,
      voice: broken,
      transcriber: rig.transcriber,
      partner: StubPartner(),
      guided: StubPartner(),
      mode: ChatMode.llm,
      topicTitle: 'x',
      persona: Persona.curiousColleague,
      questions: 1,
      autoFinishMs: 0,
    )..start();
    rig.run(micGuard);
    expect(controller.state.phase, ChatPhase.listening);
    expect(controller.state.caption, 'What would you do first?');
  });
}

class _BrokenVoice extends FakeVoiceService {
  @override
  Future<void> speak(String text, {double rate = 1.0}) async =>
      throw StateError('no engine');
}

/// A voice that takes its time to stop.
class _SlowStopVoice extends FakeVoiceService {
  final stopped = Completer<void>();
  int stops = 0;

  @override
  Future<void> stop() {
    stops++;
    return stopped.future;
  }
}
