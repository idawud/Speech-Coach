// The committed Chat content (assets/content/chat/).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_content.dart';
import 'package:speech_coach/engine/chat/analysis/lexicons.dart';
import 'package:speech_coach/engine/chat/analysis/tokens.dart';

const _folder = 'assets/content/chat';

/// The only addresses the content may link to (docs/chat-plan.md).
const _allowedUrls = {
  'https://www.nhs.uk/conditions/stammering/',
  'https://stamma.org/get-help',
  'https://stamma.org/get-help/get-help-now-or-chat-us/helpline-webchat-email',
  'https://stamma.org/get-help/people-who-stammer/therapy-courses-self-help',
  'https://www.rcslt.org/speech-and-language-therapy/',
  'https://asltip.com/find-a-speech-therapist/',
  'https://www.nhs.uk/conditions/dysarthria/',
  'https://www.toastmasters.org/find-a-club',
};

/// The measures that can be a priority (docs/chat-plan.md).
const _metrics = {
  'fillers',
  'leadWithPoint',
  'hedges',
  'pace',
  'longPauses',
  'answerLength',
  'repetitions',
  'intensifiers',
};

String _read(String name) => File('$_folder/$name').readAsStringSync();

void _expectUnique(Iterable<String> values, String what) {
  final list = values.toList();
  expect(list.toSet().length, list.length, reason: 'duplicate $what');
}

void main() {
  final content = ChatContent.parse(
    topics: _read('topics.v1.json'),
    tips: _read('tips.v1.json'),
    resources: _read('resources.v1.json'),
  );

  test('three categories with at least 15 topics each', () {
    expect(content.categories.map((c) => c.id), ['software', 'ai', 'stem']);
    for (final category in content.categories) {
      expect(category.title.trim(), isNotEmpty);
      expect(
        content.topicsIn(category.id).length,
        greaterThanOrEqualTo(15),
        reason: category.id,
      );
    }
    final ids = {for (final c in content.categories) c.id};
    for (final topic in content.topics) {
      expect(ids, contains(topic.category), reason: topic.id);
    }
  });

  test('every topic is complete, with 4 to 6 follow-ups', () {
    for (final topic in content.topics) {
      for (final text in [topic.id, topic.title, topic.opener, topic.brief]) {
        expect(text.trim(), isNotEmpty, reason: topic.id);
      }
      expect(topic.followUps.length, inInclusiveRange(4, 6), reason: topic.id);
      for (final question in topic.followUps) {
        expect(question.trim(), isNotEmpty, reason: topic.id);
      }
    }
  });

  test('ids, titles and questions are not repeated', () {
    _expectUnique(content.topics.map((t) => t.id), 'topic id');
    _expectUnique(content.topics.map((t) => t.title), 'topic title');
    _expectUnique(content.topics.map((t) => t.opener), 'opener');
    for (final topic in content.topics) {
      _expectUnique(topic.followUps, 'follow-up in ${topic.id}');
    }
    _expectUnique(content.tips.map((t) => t.id), 'tip id');
    _expectUnique(content.resources.map((r) => r.id), 'resource id');
  });

  test('links are https and only the approved ones', () {
    final urls = <String>{};
    for (final resource in content.resources) {
      final url = resource.url;
      if (resource.kind == ChatResourceKind.technique) {
        expect(url, isNull, reason: resource.id);
      } else {
        expect(url, isNotNull, reason: resource.id);
        expect(url!.scheme, 'https', reason: resource.id);
        urls.add(url.toString());
      }
      expect(resource.title.trim(), isNotEmpty);
      expect(resource.description.trim(), isNotEmpty);
      expect(resource.tags, isNotEmpty, reason: resource.id);
      expect(const ['uk', 'global', 'any'], contains(resource.region));
    }
    expect(urls, _allowedUrls);
    // No address hides in the text either.
    final all = [
      _read('topics.v1.json'),
      _read('tips.v1.json'),
      _read('resources.v1.json'),
    ].join();
    for (final match in RegExp(r'https?://[^"\s]+').allMatches(all)) {
      expect(_allowedUrls, contains(match.group(0)));
    }
  });

  test('the confidence example holds no phrase counted as a hedge', () {
    final card = content.resources.singleWhere(
      (r) => r.id == 'technique-stated-confidence',
    );
    // The last quoted sentence is the example to copy.
    final example = RegExp('"([^"]+)"')
        .allMatches(card.description)
        .last
        .group(1)!;
    expect(example, contains('because'));
    expect(hedges.find(tokenize(example)), isEmpty, reason: example);
  });

  test('the intensifier tip points at a card about intensifiers', () {
    final tip = content.tips.singleWhere((t) => t.id == 'tip-intensifiers');
    expect(
      content.resourcesFor(tip).expand((r) => r.tags),
      contains('intensifiers'),
    );
  });

  test('the seven technique cards are there', () {
    expect(
      content.resources
          .where((r) => r.kind == ChatResourceKind.technique)
          .length,
      7,
    );
  });

  test('one complete tip per measure, pointing at known resources', () {
    expect(content.tips.map((t) => t.metric).toList()..sort(), [
      ..._metrics.toList()..sort(),
    ]);
    final ids = {for (final r in content.resources) r.id};
    for (final tip in content.tips) {
      for (final text in [tip.title, tip.how, tip.drill]) {
        expect(text.trim(), isNotEmpty, reason: tip.id);
      }
      expect(tip.resourceIds, isNotEmpty, reason: tip.id);
      for (final id in tip.resourceIds) {
        expect(ids, contains(id), reason: tip.id);
      }
      expect(content.resourcesFor(tip), hasLength(tip.resourceIds.length));
    }
  });

  test('the folder is bundled', () {
    final lines = File('pubspec.yaml').readAsLinesSync();
    expect(lines.map((l) => l.trim()), contains('- $_folder/'));
  });

  test('the files are valid JSON of version 1', () {
    for (final name in ['topics', 'tips', 'resources']) {
      final json = jsonDecode(_read('$name.v1.json')) as Map<String, Object?>;
      expect(json['version'], 1, reason: name);
    }
  });
}
