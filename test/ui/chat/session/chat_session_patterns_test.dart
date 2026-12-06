// What happens to each answer's recording while its sounds are analysed: it is
// kept only until analysis is done, and gone on every path.
import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/core/models/audio_clip.dart';
import 'package:speech_coach/data/chat/chat_records.dart';
import 'package:speech_coach/engine/chat/analysis/phoneme_events.dart';
import 'package:speech_coach/engine/chat/llm/conversation_model.dart';
import 'package:speech_coach/engine/chat/llm/scripted_conversation_model.dart';
import 'package:speech_coach/engine/chat/patterns/turn_pattern_source.dart';
import 'package:speech_coach/ui/chat/session/chat_session_controller.dart';

import 'session_fakes.dart';

/// A recorder whose clips are real files in [folder].
class _FileRecorder extends LiveRecorder {
  _FileRecorder(this.folder);

  final Directory folder;
  var _n = 0;

  @override
  Future<AudioClip> stop() async {
    final clip = await super.stop();
    final file = File('${folder.path}/answer${_n++}.wav')
      ..writeAsBytesSync(List.filled(64, 1));
    return clip.copyWith(path: file.path);
  }

  @override
  Future<void> cancel() async {
    await super.cancel();
  }

  @override
  Future<void> discard(AudioClip clip) async {
    await super.discard(clip);
    final file = File(clip.path);
    if (file.existsSync()) file.deleteSync();
  }
}

/// A source that answers when told, and notes whether the clip still existed.
class _Source implements TurnPatternSource {
  final calls = <String>[];
  final answers = <Completer<List<PhonemeEvent>?>>[];
  bool existedWhenAsked = false;
  bool existedWhenAnswered = false;
  bool answerAtOnce = true;

  static const heard = [PhonemeEvent('b', 0, 60)];

  @override
  Future<List<PhonemeEvent>?> eventsFor(AudioClip clip) {
    calls.add(clip.path);
    existedWhenAsked = File(clip.path).existsSync();
    if (answerAtOnce) {
      existedWhenAnswered = File(clip.path).existsSync();
      return Future.value(heard);
    }
    final answer = Completer<List<PhonemeEvent>?>();
    answers.add(answer);
    return answer.future;
  }

  void answer([List<PhonemeEvent>? events = heard]) {
    existedWhenAnswered = File(calls.last).existsSync();
    answers.last.complete(events);
  }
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
  rig(FakeAsync async, _Source? source) {
    final guided = ScriptedConversationModel(['Where do we start?', 'Why?']);
    final recorder = _FileRecorder(folder);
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
      questions: 1,
      autoFinishMs: 3000,
      clock: async.getClock(DateTime(2026, 12, 6)).now,
      patterns: source,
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

  void finishAnswer(
    FakeAsync async,
    _FileRecorder recorder,
    ChatSessionController controller,
  ) {
    recorder.hear(1000);
    controller.finishAnswer();
    run(async);
  }

  test(
    'the sounds are found while the clip exists, then the clip is deleted',
    () {
      fakeAsync((async) {
        final source = _Source();
        final r = rig(async, source);
        listen(async, r.controller);
        finishAnswer(async, r.recorder, r.controller);

        expect(source.calls, hasLength(1));
        expect(source.existedWhenAsked, isTrue);
        expect(source.existedWhenAnswered, isTrue);
        expect(left(), isEmpty);
        final answer = r.controller.turns.firstWhere(
          (t) => t.role == ChatRole.user,
        );
        expect(answer.phonemes, _Source.heard);
        expect(r.controller.state.phase, ChatPhase.finished);
      });
    },
  );

  test('without a source nothing is analysed and the clip still goes', () {
    fakeAsync((async) {
      final r = rig(async, null);
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);
      expect(left(), isEmpty);
      expect(
        r.controller.turns.firstWhere((t) => t.role == ChatRole.user).phonemes,
        isNull,
      );
    });
  });

  test('a slow analysis holds the clip and the answer until it answers', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);

      expect(r.controller.state.phase, ChatPhase.transcribing);
      expect(left(), hasLength(1));
      source.answer();
      run(async);
      expect(source.existedWhenAnswered, isTrue);
      expect(left(), isEmpty);
      expect(r.controller.state.phase, ChatPhase.finished);
    });
  });

  test('an analysis that never answers is given up after the limit', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);
      run(async, patternAnalysisLimit - const Duration(seconds: 1));
      expect(left(), hasLength(1));
      run(async, const Duration(seconds: 2));
      expect(left(), isEmpty);
      final answer = r.controller.turns.firstWhere(
        (t) => t.role == ChatRole.user,
      );
      expect(answer.phonemes, isNull);
      expect(answer.text, 'we should start small');
    });
  });

  test('a failed analysis keeps the answer and deletes the clip', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);
      source.answer(null);
      run(async);
      expect(left(), isEmpty);
      expect(
        r.controller.turns.firstWhere((t) => t.role == ChatRole.user).phonemes,
        isNull,
      );
    });
  });

  test('on cancel (pause) the clip is deleted at once, not after the analysis', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      r.transcriber.gate = Completer<void>();
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);
      expect(left(), hasLength(1));
      expect(r.controller.state.phase, ChatPhase.transcribing);

      r.controller.pause();
      run(async);
      expect(left(), isEmpty);
      expect(r.controller.state.phase, ChatPhase.paused);
      // The analysis answering later changes nothing and leaves nothing behind.
      source.answer();
      run(async);
      expect(left(), isEmpty);
      expect(r.controller.answers, 0);
    });
  });

  test('on a recognition error the clip is deleted', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      r.transcriber.failing = true;
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);
      run(async);
      expect(r.controller.state.phase, ChatPhase.error);
      expect(left(), isEmpty);
    });
  });

  test('on dispose while analysing the clip is deleted', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      r.transcriber.gate = Completer<void>();
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);
      expect(left(), hasLength(1));
      r.controller.dispose();
      run(async);
      expect(left(), isEmpty);
    });
  });

  test('on end while analysing the clip is deleted and nothing is kept', () {
    fakeAsync((async) {
      final source = _Source()..answerAtOnce = false;
      final r = rig(async, source);
      r.transcriber.gate = Completer<void>();
      listen(async, r.controller);
      finishAnswer(async, r.recorder, r.controller);
      unawaited(r.controller.end());
      run(async);
      expect(left(), isEmpty);
      expect(r.controller.answers, 0);
    });
  });

  test('on dispose while still recording nothing is left', () {
    fakeAsync((async) {
      final r = rig(async, _Source());
      listen(async, r.controller);
      r.recorder.hear(500);
      r.controller.dispose();
      run(async);
      expect(left(), isEmpty);
      expect(r.recorder.isRecording, isFalse);
    });
  });
}
