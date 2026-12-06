/// Runs one conversation: the partner speaks, the answer is recorded and recognised,
/// and so on. No widgets here; the screen only shows [ChatSessionController.state].
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/contracts/audio_recorder.dart';
import '../../../core/contracts/clock.dart';
import '../../../core/contracts/errors.dart';
import '../../../core/contracts/live_recognition.dart';
import '../../../core/contracts/voice_service.dart';
import '../../../core/models/audio_clip.dart';
import '../../../core/models/segment.dart';
import '../../../data/chat/chat_records.dart';
import '../../../engine/chat/analysis/phoneme_events.dart';
import '../../../engine/chat/asr/speech_transcriber.dart';
import '../../../engine/chat/chat_errors.dart';
import '../../../engine/chat/device/chat_audio_session.dart';
import '../../../engine/chat/device/device_events.dart';
import '../../../engine/chat/device/interruption_machine.dart';
import '../../../engine/chat/device/long_session_guard.dart';
import '../../../engine/chat/llm/conversation_model.dart';
import '../../../engine/chat/llm/reply_cleaner.dart';
import '../../../engine/chat/llm/scripted_conversation_model.dart';
import '../../../engine/chat/patterns/turn_pattern_source.dart';

/// Pause between the partner's last word and the microphone opening, so the phone
/// does not record the end of its own voice.
const Duration micGuard = Duration(milliseconds: 250);

/// Longest answer; recording ends by itself after this.
const Duration answerLimit = Duration(seconds: 180);

/// Speech heard before trailing silence can end an answer.
const int _minSpeechMs = 250;
const double _speechThreshold = 0.5;

/// Longest an answer's clip is kept for sound analysis, counted from the moment the
/// recording stops. The clip lives until recognition AND the analysis have both
/// finished (the analysis starts at once and runs beside recognition, and the next
/// question does not wait for it); after this long the analysis is given up and the
/// clip deleted. On pause, end, abandon and dispose the clip is deleted at once; on
/// a recording or recognition error the failing answer's clip is, and earlier
/// answers' clips go when their own analyses end (at most this long).
const Duration patternAnalysisLimit = Duration(seconds: 30);

/// Said when nothing was recognised.
const String didNotCatchLine =
    "Sorry, I didn't catch that. Could you say it again?";

/// How many controllers use each model, so that one still closing down cannot unload
/// a model from under the conversation that followed it.
final Expando<int> _users = Expando<int>('chat-model-users');

/// The last cleanup of each recorder's microphone, so that a conversation that is
/// still closing it (or still opening it: "leave, then start at once") is waited for
/// before the next one opens it. The recorder allows one recording at a time.
final Expando<Future<void>> _microphone = Expando<Future<void>>(
  'chat-microphone',
);

void _hold(Object model) => _users[model] = (_users[model] ?? 0) + 1;

/// True when nobody else holds [model].
bool _release(Object model) => (_users[model] = _users[model]! - 1) == 0;

/// Where the conversation is.
enum ChatPhase {
  /// Loading the models.
  preparing,

  /// The partner is talking.
  partnerSpeaking,

  /// The microphone is on.
  listening,

  /// Recognising the answer.
  transcribing,

  /// Producing the next question.
  thinking,

  /// Interrupted (the app left the screen, a call, another app's sound, a headset
  /// change); nothing is recording. See [ChatSessionState.pauseReason].
  paused,

  /// Something failed; see [ChatSessionState.error].
  error,

  /// Over: [ChatSessionController.turns] is final.
  finished,
}

/// Why the conversation stopped working.
enum ChatSessionError {
  /// The speech model could not be loaded or failed.
  speech,

  /// The microphone may not be used.
  microphone,

  /// Recording failed.
  recording,

  /// The conversation model failed; the prepared questions can take over.
  partner,
}

/// One thing said, with what the analysis needs.
class SessionTurn {
  /// Creates a turn.
  const SessionTurn({
    required this.role,
    required this.text,
    required this.offset,
    this.duration = Duration.zero,
    this.regions = const [],
    this.speech = const [],
    this.phonemes,
  });

  /// Who spoke.
  final ChatRole role;

  /// What was said.
  final String text;

  /// When it began, from the start of the conversation.
  final Duration offset;

  /// Length of the recording (answers only).
  final Duration duration;

  /// The recognised pieces (answers only).
  final List<TranscribedRegion> regions;

  /// The recorder's speech segments, padding included (answers only).
  final List<Segment> speech;

  /// The sounds heard in the recording (answers only); null when sound analysis was
  /// off or failed. No audio.
  final List<PhonemeEvent>? phonemes;

  /// This turn with [phonemes] filled in.
  SessionTurn withPhonemes(List<PhonemeEvent>? phonemes) => SessionTurn(
    role: role,
    text: text,
    offset: offset,
    duration: duration,
    regions: regions,
    speech: speech,
    phonemes: phonemes,
  );
}

/// The sound analysis of one answer, and the clip it needs.
class _Analysis {
  _Analysis(this.clip);

  final AudioClip clip;
  final settled = Completer<void>();
  Future<List<PhonemeEvent>?> work = Future.value();

  /// Read by the source between pieces: stop and give up.
  bool cancelled = false;
  bool clipGone = false;
  bool settling = false;
  int? turn;
}

/// What the session screen shows.
@immutable
class ChatSessionState {
  /// Creates a state.
  const ChatSessionState({
    this.phase = ChatPhase.preparing,
    this.caption = '',
    this.partial = '',
    this.level = 0,
    this.question = 0,
    this.secondsLeft = 0,
    this.missed = 0,
    this.error,
    this.canUseGuided = false,
    this.pauseReason,
    this.wrapUp = false,
  });

  /// Where the conversation is.
  final ChatPhase phase;

  /// What the partner has said of the current turn.
  final String caption;

  /// The answer recognised so far.
  final String partial;

  /// Microphone level, 0 to 1.
  final double level;

  /// Number of the current question, from 1; 0 before the first.
  final int question;

  /// Time left to answer while listening.
  final int secondsLeft;

  /// Attempts in a row in which nothing was recognised.
  final int missed;

  /// Set in [ChatPhase.error].
  final ChatSessionError? error;

  /// Whether the error can be passed by using the prepared questions.
  final bool canUseGuided;

  /// Set in [ChatPhase.paused].
  final PauseReason? pauseReason;

  /// The conversation has gone on a long time: offer to wrap up.
  final bool wrapUp;

  /// A copy with the given fields replaced; [error] is kept only if given.
  ChatSessionState copyWith({
    ChatPhase? phase,
    String? caption,
    String? partial,
    double? level,
    int? question,
    int? secondsLeft,
    int? missed,
    ChatSessionError? error,
    bool canUseGuided = false,
    PauseReason? pauseReason,
    bool? wrapUp,
  }) => ChatSessionState(
    phase: phase ?? this.phase,
    caption: caption ?? this.caption,
    partial: partial ?? this.partial,
    level: level ?? this.level,
    question: question ?? this.question,
    secondsLeft: secondsLeft ?? this.secondsLeft,
    missed: missed ?? this.missed,
    error: error,
    canUseGuided: canUseGuided,
    pauseReason: pauseReason,
    wrapUp: wrapUp ?? this.wrapUp,
  );
}

/// What [ChatSessionController._think] did.
enum _Thought {
  /// The run was stopped or failed.
  over,

  /// The partner's reply was spoken as it arrived.
  spoken,

  /// A line was added and is yet to be said.
  toSay,
}

/// One attempt at running the loop; stopping it abandons whatever it is doing.
class _Run {
  final _stopped = Completer<void>();

  bool get stopped => _stopped.isCompleted;

  Future<void> get whenStopped => _stopped.future;

  void stop() {
    if (!_stopped.isCompleted) _stopped.complete();
  }

  /// [future]'s result, or null as soon as the run is stopped.
  Future<T?> unlessStopped<T>(Future<T> future) {
    // An error after the stop has nowhere to go.
    future.ignore();
    return Future.any<T?>([future, _stopped.future.then((_) => null)]);
  }
}

/// The conversation. Call [start] once and [dispose] when the screen goes.
class ChatSessionController extends ChangeNotifier {
  /// Creates the controller. [partner] produces the questions; [guided] takes over
  /// if it fails.
  ChatSessionController({
    required this.recorder,
    required this.voice,
    required this.transcriber,
    required this._partner,
    required this.guided,
    required this._mode,
    required this.topicTitle,
    this.topicBrief,
    required this.persona,
    required this.questions,
    required this.autoFinishMs,
    this.clock = systemClock,
    this.prepare,
    this.audio,
    LongSessionGuard? longSession,
    this.patterns,
  }) : _ownPartner = _partner,
       _long = longSession ?? LongSessionGuard() {
    _hold(transcriber);
    _hold(_ownPartner);
  }

  /// Audio focus, calls and headsets; null when the platform reports none.
  final ChatAudioSession? audio;

  /// Done once before anything else, such as removing old clips. Must not throw.
  final Future<void> Function()? prepare;

  /// Finds the sounds in each answer's recording, or null when speech-pattern
  /// detection is off. The recording is kept until it has answered.
  final TurnPatternSource? patterns;

  /// The partner this controller started with, which it unloads.
  final ConversationModel _ownPartner;

  /// The microphone.
  final AudioRecorder recorder;

  /// The partner's voice.
  final VoiceService voice;

  /// Speech recognition.
  final SpeechTranscriber transcriber;

  /// The prepared questions.
  final ConversationModel guided;

  /// Topic, as shown.
  final String topicTitle;

  /// The situation behind it.
  final String? topicBrief;

  /// Who the partner is.
  final Persona persona;

  /// Answers wanted.
  final int questions;

  /// Trailing silence that ends an answer; 0 is off.
  final int autoFinishMs;

  /// Time of day.
  final Clock clock;

  ConversationModel _partner;
  ChatMode _mode;
  ChatSessionState _state = const ChatSessionState();
  final _turns = <SessionTurn>[];
  DateTime? _startedAt;
  DateTime? _endedAt;
  _Run? _run;
  Future<void> _work = Future<void>.value();
  Completer<void>? _finishAnswer;
  bool _skip = false;
  bool _apologise = false;
  bool _disposed = false;
  final InterruptionMachine _interruptions = InterruptionMachine();
  final LongSessionGuard _long;
  StreamSubscription<DeviceEvent>? _deviceEvents;

  /// While paused for a call: asks now and then whether it is over, for phones that
  /// do not tell us (Android before 12).
  Timer? _callWatch;

  /// Whether the conversation wants the audio focus; see [_takeAudio].
  bool _wantFocus = false;
  final _analyses = <_Analysis>[];

  /// True from the start of an analysis until its work has really stopped (a timeout
  /// or a cancel does not stop it at once), so at most one runs at a time.
  bool _analysisBusy = false;

  /// What to show.
  ChatSessionState get state => _state;

  /// How the questions are produced (changes if the prepared ones take over).
  ChatMode get mode => _mode;

  /// The id of the model producing the questions, when it is a model.
  String? get partnerModelId => _mode == ChatMode.llm ? _partner.id : null;

  /// Everything said so far.
  List<SessionTurn> get turns => List.unmodifiable(_turns);

  /// Answers given.
  int get answers => _turns.where((t) => t.role == ChatRole.user).length;

  /// When [start] was called.
  DateTime get startedAt => _startedAt ?? clock();

  /// When the conversation finished.
  DateTime get endedAt => _endedAt ?? clock();

  /// Whether the paused conversation may be resumed now: not during a call, not
  /// while the app is off screen.
  bool get canResume => _interruptions.canResume;

  /// Completes when every answer's sound analysis is finished or given up (each
  /// after at most [patternAnalysisLimit]). Await it before reading [turns] to
  /// save them.
  Future<void> get analysesDone =>
      Future.wait([for (final a in _analyses.toList()) a.settled.future]);

  /// Completes when nothing is running any more (tests and [end]).
  Future<void> get idle => _work;

  Duration get _elapsed => clock().difference(startedAt);

  void _set(ChatSessionState next) {
    if (_disposed) return;
    _state = next;
    notifyListeners();
  }

  /// Begins the conversation.
  void start() {
    if (_startedAt != null) return;
    _startedAt = clock();
    _deviceEvents = audio?.events.listen(handle);
    if (prepare case final prepare?) _work = _work.then((_) => prepare());
    _launch();
  }

  /// Ends the answer being recorded ("I've finished").
  void finishAnswer() => _complete(_finishAnswer);

  /// Cuts the partner short; the microphone opens next.
  void skip() {
    if (_state.phase != ChatPhase.partnerSpeaking) return;
    _skip = true;
    voice.stop().ignore();
  }

  /// Stops speaking and recording; an unfinished answer is thrown away. Nothing
  /// resumes it but [resume].
  void pause([PauseReason reason = PauseReason.appHidden]) {
    if (const {
      ChatPhase.paused,
      ChatPhase.error,
      ChatPhase.finished,
    }.contains(_state.phase)) {
      return;
    }
    _interrupt();
    _stopCounting();
    _dropAudio();
    _cancelAnalyses();
    _set(
      _state.copyWith(
        phase: ChatPhase.paused,
        partial: '',
        level: 0,
        pauseReason: reason,
      ),
    );
    _watchCall();
  }

  /// How often a paused conversation asks whether a call is over.
  static const Duration callWatchEvery = Duration(seconds: 2);

  void _watchCall() {
    final audio = this.audio;
    _callWatch?.cancel();
    _callWatch = null;
    if (audio == null ||
        _disposed ||
        _state.phase != ChatPhase.paused ||
        !_interruptions.inCall) {
      return;
    }
    _callWatch = Timer.periodic(callWatchEvery, (_) async {
      try {
        if (!await audio.inCall()) handle(DeviceEvent.callEnded);
      } on Object catch (e) {
        debugPrint('Chat: could not ask about the call ($e).');
      }
    });
  }

  /// Something happened to the phone's audio or to the app: pauses if the
  /// conversation is running, and keeps a pause card up to date.
  void handle(DeviceEvent event) {
    if (_disposed) return;
    final reason = _interruptions.onEvent(event);
    if (_state.phase == ChatPhase.paused) {
      _watchCall();
      // Tells the card whether Resume can be tapped now.
      _set(
        _state.copyWith(
          phase: ChatPhase.paused,
          pauseReason: _interruptions.current ?? _state.pauseReason,
        ),
      );
    } else if (reason != null) {
      pause(reason);
    }
  }

  /// Asks the current question again, if nothing still prevents it (a call that is
  /// still on). The user's tap is the only thing that calls this.
  void resume() {
    if (_state.phase != ChatPhase.paused || !canResume) return;
    _interruptions.resumed();
    _callWatch?.cancel();
    _callWatch = null;
    _set(_state.copyWith(phase: ChatPhase.preparing));
    _launch();
  }

  /// After a partner failure, carries on with the prepared questions.
  void continueGuided() {
    if (_state.phase != ChatPhase.error || !_state.canUseGuided) return;
    _partner = guided;
    _mode = ChatMode.scripted;
    _set(_state.copyWith(phase: ChatPhase.preparing));
    _launch();
  }

  /// Ends the conversation now, keeping the finished answers. A question that was
  /// not answered is dropped.
  Future<void> end() async {
    _interrupt();
    _cancelAnalyses();
    if (_turns.isNotEmpty &&
        _turns.last.role == ChatRole.partner &&
        _turns.last.text != scriptedClosingLine) {
      _turns.removeLast();
    }
    _finish();
    await _work;
  }

  /// Stops everything; nothing will be kept.
  void abandon() {
    _interrupt();
    _stopCounting();
    _dropAudio();
    _callWatch?.cancel();
    _callWatch = null;
    _cancelAnalyses();
  }

  /// Starts finding the sounds in [clip]; null when detection is off or the last
  /// answer's analysis is still running.
  _Analysis? _startAnalysis(AudioClip clip) {
    final source = patterns;
    if (source == null || _analysisBusy) return null;
    final analysis = _Analysis(clip);
    _analysisBusy = true;
    analysis.work =
        Future.sync(
            () => source.eventsFor(clip, isCancelled: () => analysis.cancelled),
          ).then<List<PhonemeEvent>?>(
            (events) => events,
            onError: (Object e) {
              debugPrint('Chat: sound analysis failed ($e).');
              return null;
            },
          )
          ..whenComplete(() => _analysisBusy = false).ignore();
    return analysis;
  }

  /// Gives [analysis] the turn it belongs to; it ends when its work does or at the
  /// limit. The clip goes then.
  void _track(_Analysis analysis, int turn) {
    analysis.turn = turn;
    _analyses.add(analysis);
    analysis.work
        .timeout(
          patternAnalysisLimit,
          onTimeout: () {
            analysis.cancelled = true;
            return null;
          },
        )
        .then((events) => _settle(analysis, events))
        .ignore();
  }

  /// Ends [analysis]: keeps its [events] (if wanted) and deletes the clip.
  Future<void> _settle(_Analysis analysis, List<PhonemeEvent>? events) async {
    if (analysis.settling) {
      await analysis.settled.future;
      return;
    }
    analysis.settling = true;
    if (events != null && !analysis.cancelled && analysis.turn != null) {
      final turn = analysis.turn!;
      _turns[turn] = _turns[turn].withPhonemes(events);
    }
    analysis.cancelled = true;
    _analyses.remove(analysis);
    try {
      await _discardClip(analysis);
    } finally {
      if (!analysis.settled.isCompleted) analysis.settled.complete();
    }
  }

  Future<void> _discardClip(_Analysis analysis) async {
    if (analysis.clipGone) return;
    analysis.clipGone = true;
    await recorder.discard(analysis.clip);
  }

  /// Stops every analysis now and deletes its clip; the answers stay, without
  /// sounds.
  void _cancelAnalyses() {
    for (final analysis in _analyses.toList()) {
      analysis.cancelled = true;
      unawaited(_settle(analysis, null));
    }
  }

  void _finish() {
    _callWatch?.cancel();
    _callWatch = null;
    _endedAt ??= clock();
    _stopCounting();
    _dropAudio();
    _set(_state.copyWith(phase: ChatPhase.finished, partial: '', level: 0));
  }

  void _complete(Completer<void>? completer) {
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  void _stopCounting() => _long.pause(clock());

  /// Gives the audio focus back. Safe at any time, however often.
  void _dropAudio() {
    _wantFocus = false;
    final audio = this.audio;
    if (audio != null) {
      unawaited(audio.releaseFocus().catchError((Object _) {}));
    }
  }

  /// Takes the audio focus, and says why the conversation cannot start if it
  /// cannot: a call is on, or another app holds the audio.
  Future<PauseReason?> _takeAudio() async {
    final audio = this.audio;
    if (audio == null) return null;
    _wantFocus = true;
    if (await audio.inCall()) {
      _interruptions.onEvent(DeviceEvent.callStarted);
      return PauseReason.phoneCall;
    }
    _interruptions
      ..onEvent(DeviceEvent.callEnded)
      ..useRoute(await audio.route());
    if (!await audio.acquireFocus()) {
      _interruptions.onEvent(DeviceEvent.focusLost);
      return PauseReason.otherAppAudio;
    }
    if (!_wantFocus) {
      // Paused or closed while asking.
      await audio.releaseFocus();
      return null;
    }
    _interruptions.onEvent(DeviceEvent.focusGained);
    return null;
  }

  void _interrupt() {
    final run = _run;
    if (run == null || run.stopped) return;
    run.stop();
    voice.stop().ignore();
  }

  /// Runs the loop again, after whatever is still cleaning up.
  void _launch() {
    _interrupt();
    _long.run(clock());
    final run = _run = _Run();
    _work = _work.then((_) => _converse(run));
  }

  void _fail(ChatSessionError error) {
    _run?.stop();
    _stopCounting();
    _dropAudio();
    _set(
      _state.copyWith(
        phase: ChatPhase.error,
        partial: '',
        level: 0,
        error: error,
        canUseGuided:
            error == ChatSessionError.partner && _mode == ChatMode.llm,
      ),
    );
  }

  Future<void> _converse(_Run run) async {
    if (run.stopped) return;
    try {
      final blocked = await _takeAudio();
      if (run.stopped) return;
      if (blocked != null) {
        pause(blocked);
        return;
      }
      try {
        await run.unlessStopped(transcriber.load());
      } on Object catch (e) {
        debugPrint('Chat: speech recognition did not load ($e).');
        if (!run.stopped) _fail(ChatSessionError.speech);
        return;
      }
      if (run.stopped) return;
      try {
        await run.unlessStopped(_partner.load());
      } on Object catch (e) {
        debugPrint('Chat: the partner did not load ($e).');
        if (!run.stopped) _fail(ChatSessionError.partner);
        return;
      }
      while (!run.stopped) {
        _applyLength();
        if (_turns.isEmpty || _turns.last.role == ChatRole.user) {
          // The new question is spoken as it is written.
          switch (await _think(run)) {
            case _Thought.over:
              return;
            case _Thought.spoken:
              break;
            case _Thought.toSay:
              await _say(run, _turns.last.text);
              if (run.stopped) return;
          }
        } else {
          await _say(run, _apologise ? didNotCatchLine : _turns.last.text);
          if (run.stopped) return;
        }
        _apologise = false;
        final closing = _turns.last.text == scriptedClosingLine;
        if (closing) {
          _finish();
          return;
        }
        await _guard(run);
        if (run.stopped) return;
        if (!await _listen(run)) return;
      }
    } on Object catch (e, s) {
      debugPrint('Chat: the conversation failed ($e)\n$s');
      if (!run.stopped) _fail(ChatSessionError.recording);
    }
  }

  /// Checks the conversation's length before a question is (re)asked, so that
  /// answers that are never recognised cannot go on for ever: past the limit the
  /// unanswered question is dropped and the closing line is said.
  void _applyLength() {
    final level = _long.level(clock());
    if (level == LongSessionLevel.ok) return;
    if (!_state.wrapUp) _set(_state.copyWith(wrapUp: true));
    if (level != LongSessionLevel.mustFinish ||
        _turns.isEmpty ||
        _turns.last.role != ChatRole.partner ||
        _turns.last.text == scriptedClosingLine) {
      return;
    }
    _turns
      ..removeLast()
      ..add(
        SessionTurn(
          role: ChatRole.partner,
          text: scriptedClosingLine,
          offset: _elapsed,
        ),
      );
    _apologise = false;
  }

  /// Waits [micGuard], or until the run is stopped (leaving no timer behind).
  Future<void> _guard(_Run run) async {
    final waited = Completer<void>();
    final timer = Timer(micGuard, waited.complete);
    await Future.any<void>([waited.future, run.whenStopped]);
    timer.cancel();
  }

  /// Adds the partner's next line. A reply from the model is spoken sentence by
  /// sentence as it arrives ([_Thought.spoken]); the closing line is only added
  /// ([_Thought.toSay]).
  Future<_Thought> _think(_Run run) async {
    _set(_state.copyWith(phase: ChatPhase.thinking, partial: '', level: 0));
    final level = _long.level(clock());
    if (level != LongSessionLevel.ok && !_state.wrapUp) {
      _set(_state.copyWith(wrapUp: true));
    }
    if (answers >= questions || level == LongSessionLevel.mustFinish) {
      _turns.add(
        SessionTurn(
          role: ChatRole.partner,
          text: scriptedClosingLine,
          offset: _elapsed,
        ),
      );
      return run.stopped ? _Thought.over : _Thought.toSay;
    }
    final context = ConversationContext(
      topicTitle: topicTitle,
      topicBrief: topicBrief,
      persona: persona,
      history: [for (final t in _turns) ChatTurn(role: t.role, text: t.text)],
    );
    final asked = _turns.where((t) => t.role == ChatRole.partner).length + 1;
    final offset = _elapsed;
    final sentences = <String>[];
    // What has arrived but is not yet a whole sentence.
    var pending = '';
    var skipped = false;
    _skip = false;
    final iterator = StreamIterator<String>(_partner.reply(context));

    /// Shows [sentence] and says it, unless the user skipped; false when the run is
    /// over. Each sentence has been cleared by the model before it arrives here.
    Future<bool> utter(String sentence) async {
      sentences.add(sentence);
      skipped = skipped || _skip;
      _set(
        _state.copyWith(
          phase: skipped ? ChatPhase.thinking : ChatPhase.partnerSpeaking,
          caption: sentences.join(' '),
          partial: '',
          level: 0,
          question: asked > questions ? questions : asked,
        ),
      );
      if (skipped) return true;
      try {
        await run.unlessStopped(voice.speak(sentence));
      } on Object catch (e) {
        // The caption is on screen; carry on without the voice.
        debugPrint('Chat: could not speak ($e).');
      }
      return !run.stopped;
    }

    try {
      while (true) {
        final bool? more;
        try {
          more = await run.unlessStopped(iterator.moveNext());
        } on Object catch (e) {
          debugPrint('Chat: no reply from the partner (${e.runtimeType}).');
          if (run.stopped) return _Thought.over;
          if (sentences.isEmpty) {
            _fail(ChatSessionError.partner);
            return _Thought.over;
          }
          // Part of the reply is out: a half-spoken question cannot be taken
          // back, so the prepared one ends it.
          pending = '';
          break;
        }
        if (run.stopped || more == null) return _Thought.over;
        if (!more) break;
        pending += iterator.current;
        final found = sentencesOf(pending);
        // The last one is whole when it ends a sentence; the rest wait for more.
        final rest = found.isNotEmpty && !endsSentence(found.last)
            ? found.removeLast()
            : '';
        // Kept as it came, spaces included: pieces may be single words.
        pending = rest.isEmpty
            ? ''
            : pending.substring(pending.lastIndexOf(rest));
        for (final sentence in found) {
          if (!await utter(sentence)) return _Thought.over;
        }
      }
      if (pending.trim().isNotEmpty && !await utter(pending.trim())) {
        return _Thought.over;
      }
      if (sentences.isEmpty) {
        debugPrint('Chat: the partner said nothing.');
        _fail(ChatSessionError.partner);
        return _Thought.over;
      }
      if (!sentences.any(endsWithQuestion)) {
        // A reply that ends with a question is a rule; the model's own did not.
        for (final sentence in sentencesOf(
          await run.unlessStopped(guided.reply(context).join()) ?? '',
        )) {
          if (!await utter(sentence)) return _Thought.over;
        }
        if (run.stopped) return _Thought.over;
      }
    } finally {
      // Not awaited: the model may take a moment to let go of the engine.
      iterator.cancel().ignore();
    }
    final text = sentences.join(' ');
    _set(_state.copyWith(caption: text));
    _turns.add(SessionTurn(role: ChatRole.partner, text: text, offset: offset));
    return _Thought.spoken;
  }

  /// Speaks [text] sentence by sentence, showing each as it starts.
  Future<void> _say(_Run run, String text) async {
    _skip = false;
    final sentences = text.split(RegExp(r'(?<=[.!?])\s+'));
    final asked = _turns.where((t) => t.role == ChatRole.partner).length;
    var caption = '';
    for (final sentence in sentences) {
      caption = caption.isEmpty ? sentence : '$caption $sentence';
      _set(
        _state.copyWith(
          phase: ChatPhase.partnerSpeaking,
          caption: caption,
          partial: '',
          level: 0,
          question: asked > questions ? questions : asked,
        ),
      );
      try {
        await run.unlessStopped(voice.speak(sentence));
      } on Object catch (e) {
        // The caption is on screen; carry on without the voice.
        debugPrint('Chat: could not speak ($e).');
      }
      if (run.stopped) return;
      if (_skip) break;
    }
    // Skipped: show everything that was not read out.
    _set(_state.copyWith(caption: text));
  }

  /// Records and recognises one answer. False when the run is over.
  Future<bool> _listen(_Run run) async {
    final TranscriptionSession session;
    try {
      session = transcriber.startSession();
    } on ChatModelException catch (e) {
      debugPrint('Chat: speech recognition ($e).');
      _fail(ChatSessionError.speech);
      return false;
    }
    final done = _finishAnswer = Completer<void>();
    final offset = _elapsed;
    // Whoever had the microphone before us (a conversation still closing) goes first.
    final before = _microphone[recorder];
    final mine = Completer<void>();
    _microphone[recorder] = mine.future;
    final subscriptions = <StreamSubscription<Object?>>[];
    Timer? countdown;
    AudioClip? clip;
    _Analysis? analysis;
    var handedOff = false;
    var recording = false;
    var finished = false;
    var live = false;
    var speechMs = 0.0;
    var silentMs = 0.0;
    try {
      _set(
        _state.copyWith(
          phase: ChatPhase.listening,
          partial: '',
          level: 0,
          secondsLeft: answerLimit.inSeconds,
        ),
      );
      final source = recorder;
      if (source is LiveAudioSource) {
        subscriptions.add(
          (source as LiveAudioSource).liveAudio.listen((block) {
            live = true;
            session.add(block);
            final ms = block.speechChunkSamples / 16;
            for (final p in block.speechProbabilities) {
              if (p >= _speechThreshold) {
                speechMs += ms;
                silentMs = 0;
              } else {
                silentMs += ms;
              }
            }
            if (autoFinishMs > 0 &&
                speechMs >= _minSpeechMs &&
                silentMs >= autoFinishMs) {
              _complete(done);
            }
          }),
        );
      } else if (autoFinishMs > 0) {
        // No live audio: the recorder's own end-of-speech signal.
        subscriptions.add(
          recorder.silenceDetected.listen((_) => _complete(done)),
        );
      }
      subscriptions
        ..add(
          recorder.level.listen((level) {
            if (!run.stopped) _set(_state.copyWith(level: level));
          }),
        )
        ..add(
          session.partialText.listen((text) {
            if (!run.stopped) _set(_state.copyWith(partial: text));
          }),
        );

      // The microphone must never open over the partner's voice, not even after
      // a speak() that gave up waiting.
      try {
        await run.unlessStopped(voice.stop());
      } on Exception catch (e) {
        debugPrint('Chat: could not stop the voice ($e).');
      }
      if (run.stopped) return false;
      if (before != null) await run.unlessStopped(before);
      if (run.stopped) return false;
      // Never record during a call, however it began.
      if (await audio?.inCall() ?? false) {
        _interruptions.onEvent(DeviceEvent.callStarted);
        pause(PauseReason.phoneCall);
        return false;
      }
      // Stopped while asking about the call: the microphone must not open.
      if (run.stopped) return false;
      await recorder.start();
      recording = true;
      if (run.stopped) return false;
      countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
        final left = answerLimit.inSeconds - timer.tick;
        if (left <= 0) {
          _complete(done);
        } else if (!run.stopped) {
          _set(_state.copyWith(secondsLeft: left));
        }
      });
      await Future.any<void>([done.future, run.whenStopped]);
      countdown.cancel();
      if (run.stopped) return false;

      _set(_state.copyWith(phase: ChatPhase.transcribing, level: 0));
      clip = await recorder.stop();
      recording = false;
      if (run.stopped) return false;
      // Started now, beside recognition; the next question does not wait for it.
      analysis = _startAnalysis(clip);
      final segments = await recorder.speechSegments(clip);
      if (run.stopped) return false;
      final Transcript? transcript;
      try {
        transcript = await run.unlessStopped(
          live ? session.finish() : transcriber.transcribeClip(clip, segments),
        );
      } on ChatModelException catch (e) {
        debugPrint('Chat: recognition failed ($e).');
        if (!run.stopped) _fail(ChatSessionError.speech);
        return false;
      }
      if (transcript == null || run.stopped) return false;
      finished = live;

      final text = transcript.text.trim();
      if (text.isEmpty) {
        _apologise = true;
        _set(_state.copyWith(missed: _state.missed + 1));
      } else {
        _turns.add(
          SessionTurn(
            role: ChatRole.user,
            text: text,
            offset: offset,
            duration: clip.duration,
            regions: transcript.regions,
            speech: segments,
          ),
        );
        if (analysis != null) {
          _track(analysis, _turns.length - 1);
          handedOff = true;
        }
        _set(_state.copyWith(missed: 0, partial: text));
      }
      return true;
    } on MicPermissionException {
      if (!run.stopped) _fail(ChatSessionError.microphone);
      return false;
    } finally {
      countdown?.cancel();
      _finishAnswer = null;
      for (final s in subscriptions) {
        s.cancel().ignore();
      }
      if (!finished) session.cancel();
      // No audio is kept, whatever happened.
      try {
        if (recording) await recorder.cancel();
      } finally {
        try {
          // Handed on, the clip goes when its analysis ends; otherwise now.
          if (!handedOff) {
            if (analysis != null) {
              analysis.cancelled = true;
              await _settle(analysis, null);
            } else if (clip != null) {
              await recorder.discard(clip);
            }
          }
        } finally {
          // Only after the one before us has finished too, so that a waiter that
          // gave up early cannot let a third conversation overtake it.
          if (before != null) await before;
          mine.complete();
        }
      }
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _interrupt();
    _dropAudio();
    _callWatch?.cancel();
    _deviceEvents?.cancel().ignore();
    _cancelAnalyses();
    // Free the models' memory once the last step has cleaned up.
    _work = _work.then((_) async {
      // Each model is let go of whatever happens to the other.
      try {
        if (_release(transcriber)) await transcriber.unload();
      } on Object catch (e) {
        debugPrint('Chat: unloading speech recognition failed ($e).');
      }
      try {
        if (_release(_ownPartner)) await _ownPartner.unload();
      } on Object catch (e) {
        debugPrint('Chat: unloading the partner failed ($e).');
      }
    });
    super.dispose();
  }
}
