/// The isolate that owns the recognition model, so loading and recognising never run
/// on the UI isolate. Pure Dart.
library;

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import '../chat_errors.dart';
import 'recognition_engine.dart';

/// Shortest audio given to the model; shorter is padded with silence.
const int minRecognitionSamples = 8000;

/// Longest wait for one piece of audio, or for the model to be freed.
const Duration recognitionTimeout = Duration(seconds: 30);

/// Longest wait for the model to load.
const Duration recognitionLoadTimeout = Duration(seconds: 60);

const _closedMessage = 'Speech recognition was closed.';

/// A long-lived background isolate running one [RecognitionEngine]. Calls run one at
/// a time, in the order made. No call waits for ever: if the isolate dies or a call
/// takes too long, every waiting call fails and the worker is finished with
/// ([isAlive] is false).
class RecognitionWorker {
  RecognitionWorker._(
    this._isolate,
    this._commands,
    this._responses,
    this._timeout,
    this._loadTimeout,
  );

  /// Starts the isolate. [opener] must be sendable.
  static Future<RecognitionWorker> spawn(
    RecognitionEngineOpener opener, {
    Duration timeout = recognitionTimeout,
    Duration loadTimeout = recognitionLoadTimeout,
  }) async {
    final responses = ReceivePort('chat-asr-responses');
    final isolate = await Isolate.spawn(
      _workerMain,
      (responses.sendPort, opener),
      debugName: 'chat-asr',
      onError: responses.sendPort,
      onExit: responses.sendPort,
    );
    final events = StreamIterator<Object?>(responses);
    final ready = await events.moveNext() ? events.current : null;
    if (ready is! SendPort) {
      isolate.kill(priority: Isolate.immediate);
      responses.close();
      throw const ChatModelException('Speech recognition could not start.');
    }
    final worker = RecognitionWorker._(
      isolate,
      ready,
      responses,
      timeout,
      loadTimeout,
    );
    worker._listen(events);
    return worker;
  }

  final Isolate _isolate;
  final SendPort _commands;
  final ReceivePort _responses;
  final Duration _timeout;
  final Duration _loadTimeout;
  // Oldest first: the worker answers in the order asked.
  final _pending = <int, (Completer<Object?>, Duration)>{};
  Timer? _watchdog;
  var _nextId = 0;
  var _closed = false;

  /// Whether calls can still be made.
  bool get isAlive => !_closed;

  void _listen(StreamIterator<Object?> events) {
    unawaited(() async {
      while (await events.moveNext()) {
        switch (events.current) {
          case (final int id, final bool ok, final Object? value):
            final completer = _pending.remove(id)?.$1;
            if (completer == null) continue;
            _watch();
            if (ok) {
              completer.complete(value);
            } else {
              completer.completeError(ChatModelException(value! as String));
            }
          // null when the isolate exits, [error, stack] when it crashes.
          default:
            _abandon('Speech recognition stopped unexpectedly.');
        }
      }
    }());
  }

  /// Kills the isolate and fails everything waiting for it.
  void _abandon(String message) {
    if (_closed) return;
    _closed = true;
    _isolate.kill(priority: Isolate.immediate);
    _responses.close();
    _watchdog?.cancel();
    final waiting = _pending.values.toList();
    _pending.clear();
    for (final (completer, _) in waiting) {
      completer.completeError(ChatModelException(message));
    }
  }

  /// Gives the call now running its own full time, however long it queued.
  void _watch() {
    _watchdog?.cancel();
    _watchdog = _pending.isEmpty
        ? null
        : Timer(
            _pending.values.first.$2,
            () => _abandon('Speech recognition took too long.'),
          );
  }

  Future<Object?> _call(String op, Duration timeout, [Object? arg]) {
    if (_closed) {
      return Future.error(const ChatModelException(_closedMessage));
    }
    final id = _nextId++;
    final completer = Completer<Object?>();
    _pending[id] = (completer, timeout);
    _commands.send((id, op, arg));
    if (_pending.length == 1) _watch();
    return completer.future;
  }

  /// Loads the model, replacing any loaded one.
  Future<void> load(MoonshineFiles files) => _call('load', _loadTimeout, files);

  /// The words in [samples], which are copied before this returns.
  Future<String> decode(Float32List samples) async =>
      await _call('decode', _timeout, TransferableTypedData.fromList([samples]))
          as String;

  /// Frees the model and stops the isolate. Never throws.
  Future<void> close() async {
    if (_closed) return;
    try {
      await _call('unload', _timeout);
    } on ChatModelException {
      // Stuck or gone: it is killed below either way.
    }
    _abandon(_closedMessage);
  }
}

Future<void> _workerMain((SendPort, RecognitionEngineOpener) args) async {
  final (replies, opener) = args;
  final commands = ReceivePort('chat-asr-commands');
  replies.send(commands.sendPort);
  RecognitionEngine? engine;
  await for (final message in commands) {
    final (id, op, arg) = message as (int, String, Object?);
    try {
      Object? result;
      switch (op) {
        case 'load':
          engine?.free();
          engine = null;
          engine = opener(arg! as MoonshineFiles);
        case 'decode':
          var samples = (arg! as TransferableTypedData)
              .materialize()
              .asFloat32List();
          if (samples.length < minRecognitionSamples) {
            samples = Float32List(minRecognitionSamples)..setAll(0, samples);
          }
          result = engine!.decode(samples);
        case 'unload':
          engine?.free();
          engine = null;
      }
      replies.send((id, true, result));
    } catch (e) {
      replies.send((id, false, 'Speech recognition failed: $e'));
    }
  }
}
