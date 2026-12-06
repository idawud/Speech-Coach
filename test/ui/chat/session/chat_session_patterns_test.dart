// What happens to each answer's recording while its sounds are analysed: the next
// question does not wait, the clip is kept only until the analysis ends, and it is
// gone on every path.
import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';
import 'package:speech_coach/engine/chat/device/device_events.dart';
import 'package:speech_coach/engine/chat/fakes/fake_chat_audio_session.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/engine/chat/patterns/turn_pattern_source.dart';
import 'package:speech_coach/ui/chat/session/chat_session_controller.dart';

import 'session_fakes.dart';

/// A recorder whose recordings are real files in [folder], written when recording
/// starts (so cancelling mid-recording has a file to remove).
class _FileRecorder extends LiveRecorder {
  _FileRecorder(this.folder);

  final Directory folder;

  /// When set, [cancel] waits for it.
  Completer<void>? cancelGate;
  var _n = 0;
  File? _current;

  @override
  Future<void> start() async {
    await super.start();
    _current = File('${folder.path}/answer${_n++}.wav')
      ..writeAsBytesSync(List.filled(64, 1));
  }

  @override
  Future<AudioClip> stop() async {
    final clip = await super.stop();
    return clip.copyWith(path: _current!.path);
  }

  @override
  Future<void> cancel() async {
    final recording = isRecording;
    await cancelGate?.future;
    await super.cancel();
    if (recording && (_current?.existsSync() ?? false)) _current!.deleteSync();
  }

  @override
  Future<void> discard(AudioClip clip) async {
    await super.discard(clip);
    final file = File(clip.path);
    if (file.existsSync()) file.deleteSync();
  }
}

/// Answers the in-call question only when told.
class _SlowCallCheck extends FakeChatAudioSession {
  final gate = Completer<void>();

  @override
  Future<bool> inCall() async {
    await gate.future;
    return false;
  }
}

/// A source that answers when told, or throws.
class _Source implements TurnPatternSource {
  final calls = <String>[];
  final answers = <Completer<List<PhonemeEvent>?>>[];
  final cancelledChecks = <bool Function()>[];
  bool answerAtOnce = true;
  bool throwsNow = false;
  bool failsLater = false;

  static const heard = [PhonemeEvent('b', 0, 60)];

  @override
  Future<List<PhonemeEvent>?> eventsFor(
    AudioClip clip, {
    bool Function()? isCancelled,
  }) {
    calls.add(clip.path);
    if (isCancelled != null) cancelledChecks.add(isCancelled);
    if (throwsNow) throw StateError('source blew up');
    if (failsLater) return Future.error(StateError('source failed'));
    if (answerAtOnce) return Future.value(heard);
    final answer = Completer<List<PhonemeEvent>?>();
    answers.add(answer);
    return answer.future;
  }

  void answer([int which = 0, List<PhonemeEvent>? events = heard]) =>
      answers[which].complete(events);

  bool get cancelled => cancelledChecks.last();
}

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('chat_p5_'));
  tearDown(() => folder.deleteSync(recursive: true));

  List<String> left() => [for (final f in folder.listSync()) f.path];

  ({
    FakeAsync async,
    ChatSessionController controller,
    _FileRecorder recorder,
    ListTranscriber transcriber,
  })
  rig(
    FakeAsync async,
    _Source? source, {
    int questions = 1,
    _FileRecorder? shared,
    FakeChatAudioSession? audio,
  }) {
    final guided = ScriptedConversationModel(['Where do we start?', 'Why?']);
    final recorder = shared ?? _FileRecorder(folder);
    final transcriber = ListTranscriber();
    final controller = ChatSessionController(
      recorder: recorder,
      voice: GatedVoice(),
      transcriber: transcriber,
      partner: guided,
      guided: guided,
      mode: ChatMode.scripted,
      topicTitle: 'Release plans',
      persona: Persona.boardMember,
      questions: questions,
      autoFinishMs: 3000,
      clock: async.getClock(DateTime(2026, 12, 6)).now,
      patterns: source,
      audio: audio,
    );
    return (
      async: async,
      controller: controller,
      recorder: recorder,
      transcriber: transcriber,
    );
  }

  void run(FakeAsync async, [Duration time = Duration.zero]) {
    async
      ..elapse(time)
      ..flushMicrotasks();
  }

  void listen(FakeAsync async, ChatSessionController controller) {
    controller.start();
    run(async, micGuard);
    expect(controller.state.phase, ChatPhase.listening);
  }

  void answer(
    FakeAsync async,
    _FileRecorder recorder,
    ChatSessionController controller,
  ) {
    recorder.hear(1000);
    controller.finishAnswer();
    run(async);
    run(async, micGuard);
  }

  SessionTurn theAnswer(ChatSessionController c) =>
      c.turns.firstWhere((t) => t.role == ChatRole.user);

  test('the sounds are found while the clip exists, then the clip goes', () {
    fakeAsync((async) {
      final source = _Source();
      final r = rig(async, source);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      expect(source.calls, hasLength(1));
      expect(File(source.calls.single).existsSync(), isFalse);
      expect(left(), isEmpty);
      expect(r.controller.state.phase, ChatPhase.finished);
      expect(theAnswer(r.controller).phonemes, _Source.heard);
    });
  });

  test('without a source nothing is analysed and the clip still goes', () {
    fakeAsync((async) {
      final r = rig(async, null);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      expect(left(), isEmpty);
      expect(theAnswer(r.controller).phonemes, isNull);
    });
  });

  test(
    'a slow analysis does not hold up the conversation, and holds the clip',
    () {
      fakeAsync((async) {
        final source = _Source()..answerAtOnce = false;
        final r = rig(async, source, questions: 2);
        listen(async, r.controller);
        answer(async, r.recorder, r.controller);
        // The next question is already being listened to.
        expect(r.controller.state.phase, ChatPhase.listening);
        expect(r.controller.answers, 1);
        expect(left(), hasLength(2)); // the first clip, and the new recording
        source.answer();
        run(async);
        expect(left(), hasLength(1));
        expect(theAnswer(r.controller).phonemes, _Source.heard);
        r.controller.abandon();
        run(async);
        expect(left(), isEmpty);
      });
    },
  );

  test('analysesDone waits for the analyses, within the limit', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      expect(r.controller.state.phase, ChatPhase.finished);
      var done = false;
      r.controller.analysesDone.then((_) => done = true);
      run(async, const Duration(seconds: 5));
      expect(done, isFalse);
      expect(left(), hasLength(1));
      source.answer();
      run(async);
      expect(done, isTrue);
      expect(left(), isEmpty);
      expect(theAnswer(r.controller).phonemes, _Source.heard);
    });
  });

  test('an analysis that never answers is given up after the limit', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      run(async, patternAnalysisLimit - const Duration(seconds: 1));
      expect(left(), hasLength(1));
      run(async, const Duration(seconds: 2));
      expect(left(), isEmpty);
      expect(source.cancelled, isTrue);
      expect(theAnswer(r.controller).phonemes, isNull);
      expect(theAnswer(r.controller).text, 'we should start small');
    });
  });

  test('a stuck analysis is not queued behind: the next answer skips it', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source, questions: 2);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      // Past the limit: the first is given up, but its work has not stopped.
      run(async, patternAnalysisLimit + const Duration(seconds: 1));
      answer(async, r.recorder, r.controller);
      expect(r.controller.state.phase, ChatPhase.finished);
      expect(source.calls, hasLength(1));
      expect(left(), isEmpty);
      final answers = r.controller.turns.where((t) => t.role == ChatRole.user);
      expect(answers.map((t) => t.phonemes), [null, null]);
      // Once the work really ends, the next answer is analysed again.
      source.answer();
      run(async);
    });
  });

  test('a failed analysis keeps the answer and deletes the clip', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      source.answer(0, null);
      run(async);
      expect(left(), isEmpty);
      expect(theAnswer(r.controller).phonemes, isNull);
    });
  });

  test('a source that throws, now or later, cannot end the conversation', () {
    for (final later in [false, true]) {
      fakeAsync((async) {
        final source = _Source()
          ..throwsNow = !later
          ..failsLater = later;
        final r = rig(async, source);
        listen(async, r.controller);
        answer(async, r.recorder, r.controller);
        expect(r.controller.state.phase, ChatPhase.finished);
        expect(r.controller.state.error, isNull);
        expect(left(), isEmpty);
        expect(theAnswer(r.controller).text, 'we should start small');
        expect(theAnswer(r.controller).phonemes, isNull);
      });
    }
  });

  test(
    'pause after the transcript keeps the answer and deletes the clip now',
    () {
      fakeAsync((async) {
        final source = _Source()..answerAtOnce = false;
        final r = rig(async, source, questions: 2);
        listen(async, r.controller);
        answer(async, r.recorder, r.controller);
        expect(left(), hasLength(2));
        r.controller.pause();
        run(async);
        expect(left(), isEmpty);
        expect(source.cancelled, isTrue);
        expect(r.controller.answers, 1);
        expect(theAnswer(r.controller).phonemes, isNull);
        // The analysis answering later changes nothing.
        source.answer();
        run(async);
        expect(theAnswer(r.controller).phonemes, isNull);
        expect(left(), isEmpty);
      });
    },
  );

  test('end with a slow analysis keeps the finished answer', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source, questions: 2);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      unawaited(r.controller.end());
      run(async);
      expect(r.controller.state.phase, ChatPhase.finished);
      expect(r.controller.answers, 1);
      expect(theAnswer(r.controller).text, 'we should start small');
      expect(theAnswer(r.controller).phonemes, isNull);
      expect(left(), isEmpty);
      var settled = false;
      r.controller.analysesDone.then((_) => settled = true);
      run(async);
      expect(settled, isTrue);
    });
  });

  test('cancelling before the transcript deletes the clip at once', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      r.transcriber.gate = Completer<void>();
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      expect(r.controller.state.phase, ChatPhase.transcribing);
      expect(left(), hasLength(1));
      r.controller.pause();
      run(async);
      expect(left(), isEmpty);
      expect(source.cancelled, isTrue);
      expect(r.controller.answers, 0);
      source.answer();
      run(async);
      expect(left(), isEmpty);
    });
  });

  test('an empty recognition deletes the clip and cancels the analysis', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      r.transcriber.texts = [''];
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      expect(r.controller.answers, 0);
      expect(source.cancelled, isTrue);
      expect(left(), hasLength(1)); // only the new recording
      r.controller.abandon();
      run(async);
      expect(left(), isEmpty);
    });
  });

  test('on a recognition error the clip is deleted', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      r.transcriber.failing = true;
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      expect(r.controller.state.phase, ChatPhase.error);
      expect(left(), isEmpty);
      expect(source.cancelled, isTrue);
    });
  });

  test('on dispose while analysing the clip is deleted', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source, questions: 2);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      r.controller.dispose();
      run(async);
      expect(left(), isEmpty);
      expect(source.cancelled, isTrue);
    });
  });

  test('on dispose while still recording the recording is removed', () {
    fakeAsync((async) {
      final r = rig(async, _Source());
      listen(async, r.controller);
      r.recorder.hear(500);
      expect(left(), hasLength(1));
      r.controller.dispose();
      run(async);
      expect(left(), isEmpty);
      expect(r.recorder.isRecording, isFalse);
    });
  });

  test(
    'pausing during an analysis cancels it; the next conversation waits',
    () {
      fakeAsync((async) {
        final source = _Source()..answerAtOnce = false;
        final first = rig(async, source, questions: 2);
        listen(async, first.controller);
        answer(async, first.recorder, first.controller);
        // Analysing the first answer while the second question is recorded.
        expect(first.controller.state.phase, ChatPhase.listening);
        expect(left(), hasLength(2));
        final gate = first.recorder.cancelGate = Completer<void>();
        first.controller
          ..pause()
          ..dispose();
        run(async);
        expect(source.cancelled, isTrue);
        expect(first.controller.state.phase, ChatPhase.paused);

        final second = rig(async, null, shared: first.recorder);
        second.controller.start();
        run(async, micGuard);
        // Still behind the first one's cleanup: the microphone is not opened again.
        expect(first.recorder.startCount, 2);
        gate.complete();
        run(async);
        expect(first.recorder.startCount, 3);
        expect(left(), hasLength(1)); // only the new conversation's recording
        second.controller.dispose();
        run(async);
        expect(left(), isEmpty);
      });
    },
  );

  test('a call interrupting an analysis leaves no clip behind', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final phone = FakeChatAudioSession();
      final r = rig(async, source, questions: 2, audio: phone);
      listen(async, r.controller);
      answer(async, r.recorder, r.controller);
      expect(left(), hasLength(2));
      phone.callOn = true;
      phone.emit(DeviceEvent.callStarted);
      run(async);
      expect(r.controller.state.phase, ChatPhase.paused);
      expect(r.controller.state.pauseReason, PauseReason.phoneCall);
      expect(source.cancelled, isTrue);
      expect(left(), isEmpty);
      expect(r.recorder.isRecording, isFalse);
      // The answer stays, without its sounds.
      expect(theAnswer(r.controller).phonemes, isNull);
      r.controller.dispose();
      run(async);
      expect(left(), isEmpty);
    });
  });

  for (final how in ['pause', 'abandon', 'dispose']) {
    test('$how while asking about a call never opens the microphone', () {
      fakeAsync((async) {
        final phone = _SlowCallCheck();
        final r = rig(async, null, audio: phone);
        r.controller.start();
        run(async, micGuard);
        expect(r.recorder.startCount, 0);
        switch (how) {
          case 'pause':
            r.controller.pause();
          case 'abandon':
            r.controller.abandon();
          default:
            r.controller.dispose();
        }
        run(async);
        phone.gate.complete();
        run(async);
        expect(r.recorder.startCount, 0);
        expect(r.recorder.isRecording, isFalse);
        expect(left(), isEmpty);
      });
    });
  }

  test('pausing while the recording stops starts no analysis', () {
    fakeAsync((async) {
      final source = _Source();
      final r = rig(async, source);
      listen(async, r.controller);
      final gate = r.recorder.stopGate = Completer<void>();
      r.recorder.hear(1000);
      r.controller.finishAnswer();
      run(async);
      r.controller.pause();
      gate.complete();
      run(async, micGuard);
      expect(source.calls, isEmpty);
      expect(left(), isEmpty);
    });
  });
}
