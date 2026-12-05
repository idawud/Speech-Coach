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

/// A long-lived background isolate running one [RecognitionEngine]. Calls run one at
/// a time, in the order made.
class RecognitionWorker {
  RecognitionWorker._(this._isolate, this._commands, this._responses);

  /// Starts the isolate. [opener] must be sendable.
  static Future<RecognitionWorker> spawn(RecognitionEngineOpener opener) async {
    final responses = ReceivePort('chat-asr-responses');
    final isolate = await Isolate.spawn(
      _workerMain,
      (responses.sendPort, opener),
      debugName: 'chat-asr',
      errorsAreFatal: false,
    );
    final events = StreamIterator(responses);
    await events.moveNext();
    final worker = RecognitionWorker._(
      isolate,
      events.current as SendPort,
      responses,
    );
    worker._listen(events);
    return worker;
  }

  final Isolate _isolate;
  final SendPort _commands;
  final ReceivePort _responses;
  final _pending = <int, Completer<Object?>>{};
  var _nextId = 0;
  var _closed = false;

  void _listen(StreamIterator<dynamic> events) {
    unawaited(() async {
      while (await events.moveNext()) {
        final (id, ok, value) = events.current as (int, bool, Object?);
        final completer = _pending.remove(id);
        if (completer == null) continue;
        if (ok) {
          completer.complete(value);
        } else {
          completer.completeError(ChatModelException(value! as String));
        }
      }
    }());
  }

  Future<Object?> _call(String op, [Object? arg]) {
    if (_closed) {
      return Future.error(
        const ChatModelException('Speech recognition was closed.'),
      );
    }
    final id = _nextId++;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    _commands.send((id, op, arg));
    return completer.future;
  }

  /// Loads the model, replacing any loaded one.
  Future<void> load(MoonshineFiles files) => _call('load', files);

  /// The words in [samples], which are copied before this returns.
  Future<String> decode(Float32List samples) async =>
      await _call('decode', TransferableTypedData.fromList([samples]))
          as String;

  /// Frees the model and stops the isolate.
  Future<void> close() async {
    if (_closed) return;
    try {
      await _call('unload');
    } finally {
      _closed = true;
      _isolate.kill();
      _responses.close();
      for (final c in _pending.values) {
        c.completeError(
          const ChatModelException('Speech recognition was closed.'),
        );
      }
      _pending.clear();
    }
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
