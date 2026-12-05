import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/dictionary/dictionary_repository.dart';

import 'sample_dictionary.dart';

class _Bundle extends CachingAssetBundle {
  String? text;
  int loads = 0;

  @override
  Future<ByteData> load(String key) async {
    loads++;
    final value = text;
    if (value == null || key != BundledDictionaryRepository.asset) {
      throw FlutterError('missing $key');
    }
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(value)));
  }
}

void main() {
  test('loads once and keeps the dictionary', () async {
    final bundle = _Bundle()
      ..text = utf8.decode(dictionaryBytes(sampleDictionaryJson()));
    final repo = BundledDictionaryRepository(bundle: bundle);
    final a = await repo.load();
    expect(await repo.load(), same(a));
    expect(a.lookup('ran')!.word, 'run');
    expect(bundle.loads, 1);
  });

  test('a missing or bad asset fails and is retried', () async {
    final bundle = _Bundle();
    final repo = BundledDictionaryRepository(bundle: bundle);
    await expectLater(repo.load(), throwsA(isA<FlutterError>()));
    bundle.text = 'not a dictionary';
    await expectLater(repo.load(), throwsFormatException);
    bundle.text = '#dictionary 9\n';
    await expectLater(repo.load(), throwsFormatException);
    bundle.text = utf8.decode(dictionaryBytes(sampleDictionaryJson()));
    expect((await repo.load()).length, 8);
  });

  test('in-memory repository and provider', () async {
    final d = sampleDictionary();
    expect(await InMemoryDictionaryRepository(d).load(), same(d));
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      container.read(dictionaryRepositoryProvider),
      isA<BundledDictionaryRepository>(),
    );
  });
}
