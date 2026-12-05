import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dictionary.dart';

/// Loads the offline dictionary.
abstract interface class DictionaryRepository {
  /// The dictionary. Throws when it cannot be read.
  Future<Dictionary> load();
}

/// The dictionary bundled with the app, read once on first use and indexed off the
/// UI isolate. A failed load is tried again on the next call.
class BundledDictionaryRepository implements DictionaryRepository {
  /// Reads from [bundle] (defaults to [rootBundle]).
  BundledDictionaryRepository({this._bundle});

  /// Asset path.
  static const asset = 'assets/content/dictionary.v2.txt';

  final AssetBundle? _bundle;
  Future<Dictionary>? _loaded;

  @override
  Future<Dictionary> load() => _loaded ??= _read();

  Future<Dictionary> _read() async {
    try {
      final data = await (_bundle ?? rootBundle).load(asset);
      return await _parse(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } catch (_) {
      _loaded = null;
      rethrow;
    }
  }

  // Static, so the isolate closure captures only the bytes.
  static Future<Dictionary> _parse(Uint8List bytes) =>
      Isolate.run(() => Dictionary.parse(bytes));
}

/// A dictionary already in memory (tests and previews).
class InMemoryDictionaryRepository implements DictionaryRepository {
  /// Serves [dictionary].
  InMemoryDictionaryRepository(this.dictionary);

  /// The dictionary served.
  final Dictionary dictionary;

  @override
  Future<Dictionary> load() async => dictionary;
}

/// The dictionary. Tests override it with [InMemoryDictionaryRepository].
final dictionaryRepositoryProvider = Provider<DictionaryRepository>(
  (ref) => BundledDictionaryRepository(),
);
