import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_content.dart';
import 'package:speech_coach/data/chat/chat_content_repository.dart';

/// Serves the committed files; fails the first [failures] loads.
class _Bundle extends CachingAssetBundle {
  _Bundle({this.failures = 0});

  int failures;
  int loads = 0;

  @override
  Future<ByteData> load(String key) async {
    loads++;
    if (failures > 0) {
      failures--;
      throw StateError('unreadable');
    }
    return ByteData.sublistView(File(key).readAsBytesSync());
  }
}

void main() {
  test('the bundled repository reads the three files once', () async {
    final bundle = _Bundle();
    final repo = BundledChatContentRepository(bundle: bundle);
    final content = await repo.load();
    expect(await repo.load(), same(content));
    expect(bundle.loads, 3);
    final topic = content.topics.first;
    expect(content.topic(topic.id), same(topic));
    expect(content.topic('nope'), isNull);
    expect(content.topic(null), isNull);
    expect(content.tip(content.tips.first.id), same(content.tips.first));
    expect(content.tip('nope'), isNull);
  });

  test('a failed load is tried again', () async {
    final repo = BundledChatContentRepository(bundle: _Bundle(failures: 1));
    await expectLater(repo.load(), throwsStateError);
    expect((await repo.load()).topics, isNotEmpty);
  });

  test('the provider serves the repository content', () async {
    final content = await BundledChatContentRepository(bundle: _Bundle())
        .load();
    final container = ProviderContainer(
      overrides: [
        chatContentRepositoryProvider.overrideWithValue(
          InMemoryChatContentRepository(content),
        ),
      ],
    );
    addTearDown(container.dispose);
    expect(await container.read(chatContentProvider.future), same(content));
    expect(
      ProviderContainer().read(chatContentRepositoryProvider),
      isA<BundledChatContentRepository>(),
    );
  });

  test('bad content is a FormatException', () {
    final empty = jsonEncode({'version': 1, 'tips': <Object?>[]});
    for (final bad in [
      'not json',
      '[]',
      jsonEncode({'version': 2}),
      jsonEncode({'version': 1}),
    ]) {
      expect(
        () => ChatContent.parse(topics: bad, tips: empty, resources: empty),
        throwsFormatException,
        reason: bad,
      );
    }
  });

  test('there are six generic probes', () {
    expect(genericProbes, hasLength(6));
    expect(genericProbes.toSet(), hasLength(6));
  });
}
