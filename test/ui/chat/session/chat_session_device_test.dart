// What audio focus, calls, headsets, long sessions and a quick leave-and-start do to
// a conversation, on a fake clock and fake phone.
import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/device/device_events.dart';
import 'package:speech_coach/engine/chat/device/long_session_guard.dart';
import 'package:speech_coach/engine/chat/fakes/fake_chat_audio_session.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/ui/chat/session/chat_session_controller.dart';

import 'session_fakes.dart';

class _Rig {
  _Rig(
    this.async, {
    int questions = 2,
    LiveRecorder? recorder,
    FakeChatAudioSession? audio,
    this.guard,
  }) : live = recorder ?? LiveRecorder(),
       audio = audio ?? FakeChatAudioSession() {
    controller = make(questions);
  }

  final FakeAsync async;
  final LiveRecorder live;
  final FakeChatAudioSession audio;
  final LongSessionGuard? guard;
  final voice = GatedVoice();
  final transcriber = ListTranscriber();
  late ChatSessionController controller;

  ChatSessionController make(int questions) {
    final guided = ScriptedConversationModel([
      for (var i = 1; i <= questions; i++) 'Question number $i?',
    ]);
    final clock = async.getClock(DateTime(2026, 12, 6, 9));
    return ChatSessionController(
      recorder: live,
      voice: voice,
      transcriber: transcriber,
      partner: guided,
      guided: guided,
      mode: ChatMode.scripted,
      topicTitle: 'Release plans',
      persona: Persona.boardMember,
      questions: questions,
      autoFinishMs: 3000,
      clock: clock.now,
      audio: audio,
      longSession: guard,
    );
  }

  ChatPhase get phase => controller.state.phase;
  PauseReason? get reason => controller.state.pauseReason;

  void run([Duration time = Duration.zero]) {
    async
      ..elapse(time)
      ..flushMicrotasks();
  }

  void toListening() {
    controller.start();
    run(micGuard);
    expect(phase, ChatPhase.listening);
  }
}

void _test(String name, void Function(FakeAsync async) body) =>
    test(name, () => fakeAsync(body));

void main() {
  group('audio focus', () {
    _test('is held for the conversation and given back when it ends', (async) {
      final rig = _Rig(async)..toListening();
      expect(rig.audio.held, isTrue);
      expect(rig.audio.listening, isTrue);
      rig.live.hear(1000);
      rig.controller.finishAnswer();
      rig.run(micGuard);
      rig.live.hear(1000);
      rig.controller.finishAnswer();
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.finished);
      expect(rig.audio.held, isFalse);
    });

    _test('another app taking the audio pauses and closes the microphone', (
      async,
    ) {
      final rig = _Rig(async)..toListening();
      rig.live.hear(1000);
      rig.audio.emit(DeviceEvent.focusLost);
      rig.run();
      expect(rig.phase, ChatPhase.paused);
      expect(rig.reason, PauseReason.otherAppAudio);
      expect(rig.live.isRecording, isFalse);
      expect(rig.live.cancelled, 1);
      expect(rig.audio.held, isFalse);
      expect(rig.controller.answers, 0);
      expect(rig.live.discarded, isEmpty);
    });

    _test('while the partner speaks, nothing is recorded afterwards', (async) {
      final rig = _Rig(async);
      rig.voice.hold = true;
      rig.controller.start();
      rig.run();
      rig.audio.emit(DeviceEvent.focusLost);
      rig.run(const Duration(seconds: 5));
      expect(rig.phase, ChatPhase.paused);
      expect(rig.live.startCount, 0);
    });

    _test('regaining the audio does not resume; the user does', (async) {
      final rig = _Rig(async)..toListening();
      rig.audio.emit(DeviceEvent.focusLost);
      rig.run();
      rig.audio.emit(DeviceEvent.focusGained);
      rig.run(const Duration(minutes: 5));
      expect(rig.phase, ChatPhase.paused);
      expect(rig.live.startCount, 1);
      expect(rig.controller.canResume, isTrue);

      final before = rig.voice.said.length;
      rig.controller.resume();
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.listening);
      expect(rig.voice.said.skip(before), ['Question number 1?']);
      expect(rig.live.startCount, 2);
      expect(rig.audio.held, isTrue);
    });

    _test('resuming while the other app still has the audio pauses again', (
      async,
    ) {
      final rig = _Rig(async)..toListening();
      rig.audio.emit(DeviceEvent.focusLost);
      rig.run();
      rig.audio.focusAvailable = false;
      rig.controller.resume();
      rig.run();
      expect(rig.phase, ChatPhase.paused);
      expect(rig.reason, PauseReason.otherAppAudio);
      expect(rig.live.startCount, 1);
      rig.audio.focusAvailable = true;
      rig.controller.resume();
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.listening);
    });

    _test('is given back on failure, abandoning and disposing', (async) {
      final rig = _Rig(async)..toListening();
      rig.transcriber.failing = true;
      rig.live.hear(1000);
      rig.controller.finishAnswer();
      rig.run();
      expect(rig.phase, ChatPhase.error);
      expect(rig.audio.held, isFalse);

      final other = _Rig(async)..toListening();
      other.controller.abandon();
      other.run();
      expect(other.audio.held, isFalse);

      final last = _Rig(async)..toListening();
      last.controller.dispose();
      last.run();
      expect(last.audio.held, isFalse);
      expect(last.audio.listening, isFalse);
      // A late event reaches nobody.
      last.audio.emit(DeviceEvent.focusLost);
    });

    _test('asking while the conversation is closed leaves nothing held', (
      async,
    ) {
      final rig = _Rig(async);
      rig.controller.start();
      rig.controller.pause();
      rig.run(const Duration(seconds: 3));
      expect(rig.audio.held, isFalse);
    });
  });

  group('phone calls', () {
    _test('a call pauses; Resume stays off until it ends, then asks again', (
      async,
    ) {
      final rig = _Rig(async)..toListening();
      rig.audio.callOn = true;
      rig.audio.emit(DeviceEvent.callStarted);
      rig.run();
      expect(rig.phase, ChatPhase.paused);
      expect(rig.reason, PauseReason.phoneCall);
      expect(rig.controller.canResume, isFalse);
      expect(rig.live.isRecording, isFalse);

      rig.controller.resume();
      rig.run(const Duration(minutes: 3));
      expect(rig.phase, ChatPhase.paused);
      expect(rig.live.startCount, 1);

      rig.audio.callOn = false;
      rig.audio.emit(DeviceEvent.callEnded);
      rig.run(const Duration(minutes: 1));
      // Still waiting for the user.
      expect(rig.phase, ChatPhase.paused);
      expect(rig.controller.canResume, isTrue);
      expect(rig.live.startCount, 1);
      rig.controller.resume();
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.listening);
    });

    _test('a call that ends without telling us is noticed while paused', (
      async,
    ) {
      final rig = _Rig(async)..toListening();
      rig.audio.callOn = true;
      rig.audio.emit(DeviceEvent.callStarted);
      rig.run();
      expect(rig.controller.canResume, isFalse);
      rig.audio.callOn = false;
      rig.run(ChatSessionController.callWatchEvery);
      expect(rig.controller.canResume, isTrue);
      // Still waiting for the user.
      expect(rig.phase, ChatPhase.paused);
      rig.run(const Duration(minutes: 1));
      expect(rig.phase, ChatPhase.paused);
      rig.controller.dispose();
    });

    _test(
      'focus lost, then a call and its end: the call card, not another app',
      (async) {
        final rig = _Rig(async)..toListening();
        rig.audio.emit(DeviceEvent.focusLost);
        rig.run();
        expect(rig.reason, PauseReason.otherAppAudio);
        rig.audio.callOn = true;
        rig.audio.emit(DeviceEvent.callStarted);
        rig.run();
        expect(rig.reason, PauseReason.phoneCall);
        rig.audio.callOn = false;
        rig.audio.emit(DeviceEvent.callEnded);
        rig.audio.emit(DeviceEvent.focusGained);
        rig.run();
        expect(rig.reason, PauseReason.phoneCall);
        expect(rig.controller.canResume, isTrue);
      },
    );

    _test('a call already on when the conversation starts records nothing', (
      async,
    ) {
      final rig = _Rig(async);
      rig.audio.callOn = true;
      rig.controller.start();
      rig.run(const Duration(seconds: 5));
      expect(rig.phase, ChatPhase.paused);
      expect(rig.reason, PauseReason.phoneCall);
      expect(rig.voice.said, isEmpty);
      expect(rig.live.startCount, 0);
    });

    _test('a call that began without any event still stops the microphone', (
      async,
    ) {
      final rig = _Rig(async);
      rig.controller.start();
      rig.run();
      // The call starts while the partner is still talking; no event reaches us.
      rig.audio.callOn = true;
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.paused);
      expect(rig.reason, PauseReason.phoneCall);
      expect(rig.live.startCount, 0);
    });
  });

  group('headsets and routes', () {
    _test('disconnecting the headset pauses before the voice goes loud', (
      async,
    ) {
      final rig = _Rig(async);
      rig.audio.currentRoute = AudioRoute.bluetooth;
      rig.toListening();
      rig.audio.emit(const DeviceEvent.route(AudioRoute.builtIn));
      rig.run();
      expect(rig.phase, ChatPhase.paused);
      expect(rig.reason, PauseReason.headsetRemoved);
      expect(rig.live.isRecording, isFalse);
      expect(rig.controller.canResume, isTrue);
    });

    _test('connecting one pauses too, and resuming accepts it', (async) {
      final rig = _Rig(async)..toListening();
      rig.audio.currentRoute = AudioRoute.wired;
      rig.audio.emit(const DeviceEvent.route(AudioRoute.wired));
      rig.run();
      expect(rig.reason, PauseReason.deviceChanged);
      rig.controller.resume();
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.listening);
      // Same device again: nothing happens.
      rig.audio.emit(const DeviceEvent.route(AudioRoute.wired));
      rig.run();
      expect(rig.phase, ChatPhase.listening);
    });

    _test('a headset already connected at the start is not a change', (async) {
      final rig = _Rig(async);
      rig.audio.currentRoute = AudioRoute.bluetooth;
      rig.toListening();
      rig.audio.emit(const DeviceEvent.route(AudioRoute.bluetooth));
      rig.run();
      expect(rig.phase, ChatPhase.listening);
    });
  });

  group('the app leaving the screen', () {
    _test('hiding pauses, showing only allows Resume', (async) {
      final rig = _Rig(async)..toListening();
      rig.controller.handle(DeviceEvent.appHidden);
      rig.run();
      expect(rig.phase, ChatPhase.paused);
      expect(rig.reason, PauseReason.appHidden);
      expect(rig.controller.canResume, isFalse);
      expect(rig.live.isRecording, isFalse);
      rig.controller.handle(DeviceEvent.appHidden);
      rig.controller.handle(DeviceEvent.appShown);
      rig.run(const Duration(minutes: 2));
      expect(rig.phase, ChatPhase.paused);
      expect(rig.controller.canResume, isTrue);
      rig.controller.resume();
      rig.run(micGuard);
      expect(rig.phase, ChatPhase.listening);
    });

    _test('a call while the app is hidden shows the call', (async) {
      final rig = _Rig(async)..toListening();
      rig.controller.handle(DeviceEvent.appHidden);
      rig.audio.emit(DeviceEvent.callStarted);
      rig.run();
      expect(rig.reason, PauseReason.phoneCall);
    });

    _test('without an audio session the lifecycle alone still works', (async) {
      final guided = ScriptedConversationModel(['One?', 'Two?']);
      final controller = ChatSessionController(
        recorder: LiveRecorder(),
        voice: GatedVoice(),
        transcriber: ListTranscriber(),
        partner: guided,
        guided: guided,
        mode: ChatMode.scripted,
        topicTitle: 'T',
        persona: Persona.boardMember,
        questions: 2,
        autoFinishMs: 3000,
        clock: async.getClock(DateTime(2026)).now,
      )..start();
      async
        ..elapse(micGuard)
        ..flushMicrotasks();
      controller.handle(DeviceEvent.appHidden);
      expect(controller.state.phase, ChatPhase.paused);
      controller.handle(DeviceEvent.appShown);
      controller.resume();
      async
        ..elapse(micGuard)
        ..flushMicrotasks();
      expect(controller.state.phase, ChatPhase.listening);
    });
  });

  group('a long conversation', () {
    _test('offers to wrap up after 15 minutes and ends itself after 30', (
      async,
    ) {
      final rig = _Rig(async, questions: 40)..toListening();
      expect(rig.controller.state.wrapUp, isFalse);
      // Every answer runs out its 3 minutes.
      rig.run(const Duration(minutes: 14));
      expect(rig.controller.state.wrapUp, isFalse);
      rig.run(const Duration(minutes: 2));
      expect(rig.controller.state.wrapUp, isTrue);
      expect(rig.phase, isNot(ChatPhase.finished));
      rig.run(const Duration(minutes: 16));
      expect(rig.phase, ChatPhase.finished);
      expect(rig.controller.turns.last.text, scriptedClosingLine);
      expect(rig.controller.answers, lessThan(40));
      expect(rig.audio.held, isFalse);
    });

    // Six active minutes, three hours paused, then five more minutes: the next
    // question is asked (and the guard consulted) after the pause.
    ({bool wrapUp, bool finished}) pausedScenario(
      FakeAsync async,
      LongSessionGuard? guard,
    ) {
      final rig = _Rig(async, questions: 40, guard: guard)..toListening();
      rig.run(const Duration(minutes: 6));
      rig.audio.emit(DeviceEvent.focusLost);
      rig.run(const Duration(hours: 3));
      rig.audio.emit(DeviceEvent.focusGained);
      rig.controller.resume();
      rig.run(const Duration(minutes: 5));
      return (
        wrapUp: rig.controller.state.wrapUp,
        finished: rig.phase == ChatPhase.finished,
      );
    }

    _test('time spent paused does not count', (async) {
      final result = pausedScenario(async, null);
      expect(result.wrapUp, isFalse);
      expect(result.finished, isFalse);
    });

    _test('positive control: a guard that counted the pause would fail it', (
      async,
    ) {
      final result = pausedScenario(async, _CountsPauses());
      expect(result.wrapUp, isTrue);
      expect(result.finished, isTrue);
    });

    _test('answers that are never recognised still end the conversation', (
      async,
    ) {
      final rig = _Rig(async, questions: 40);
      rig.transcriber.texts = [''];
      rig.toListening();
      rig.run(const Duration(minutes: 20));
      expect(rig.controller.state.wrapUp, isTrue);
      expect(rig.controller.answers, 0);
      rig.run(const Duration(minutes: 21));
      expect(rig.phase, ChatPhase.finished);
      expect(rig.controller.turns.last.text, scriptedClosingLine);
      expect(rig.audio.held, isFalse);
    });

    _test('past the limit, resuming does not ask the question again', (async) {
      final rig = _Rig(async, questions: 40);
      rig.transcriber.texts = [''];
      rig.toListening();
      rig.run(const Duration(minutes: 29));
      rig.audio.emit(DeviceEvent.focusLost);
      rig.run();
      rig.run(const Duration(minutes: 5));
      expect(rig.phase, ChatPhase.paused);
      // Still under the limit: the active time paused for 5 minutes was not counted.
      rig.audio.emit(DeviceEvent.focusGained);
      rig.controller.resume();
      rig.run(const Duration(minutes: 4));
      expect(rig.phase, ChatPhase.finished);
    });
  });

  group('leaving and starting again at once', () {
    _test('the new conversation waits for the old microphone', (async) {
      final live = LiveRecorder();
      final first = _Rig(async, recorder: live);
      final gate = live.startGate = Completer<void>();
      first.controller.start();
      first.run(micGuard);
      // The microphone is still opening when the user leaves.
      first.controller
        ..abandon()
        ..dispose();
      first.run();

      final second = _Rig(async, recorder: live);
      second.controller.start();
      second.run(micGuard);
      expect(second.phase, ChatPhase.listening);
      expect(live.isRecording, isFalse);

      gate.complete();
      second.run();
      expect(second.phase, ChatPhase.listening);
      expect(second.controller.state.error, isNull);
      expect(live.isRecording, isTrue);
      expect(live.startCount, 2);
      second.controller.dispose();
      second.run();
    });
  });
}

/// A broken guard: pausing does not stop the clock.
class _CountsPauses extends LongSessionGuard {
  @override
  void pause(DateTime now) {}
}
