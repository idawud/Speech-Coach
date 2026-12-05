/// The bundled Chat content (`assets/content/chat/`): topics, tips and resources.
/// All of it is original writing; links are only the ones in docs/chat-plan.md.
library;

import 'dart:convert';

/// Follow-up questions usable on any topic, in the order they are tried.
const List<String> genericProbes = [
  "What's the one-sentence version of that?",
  'What would you recommend, and why?',
  "What's the biggest risk?",
  'Can you give me a concrete example?',
  'How would you explain that to a non-technical board member?',
  'What would you do in the first 90 days?',
];

/// A group of topics.
class ChatCategory {
  /// Creates a category.
  const ChatCategory({required this.id, required this.title});

  /// `software`, `ai` or `stem`.
  final String id;

  /// Name shown to the user.
  final String title;
}

/// Something to talk about.
class ChatTopic {
  /// Creates a topic.
  const ChatTopic({
    required this.id,
    required this.category,
    required this.title,
    required this.opener,
    required this.brief,
    required this.followUps,
  });

  /// Stable id saved with a session.
  final String id;

  /// [ChatCategory.id].
  final String category;

  /// Short name.
  final String title;

  /// The first question.
  final String opener;

  /// The situation behind the question.
  final String brief;

  /// Four to six further questions, in order.
  final List<String> followUps;
}

/// What a [ChatResource] is.
enum ChatResourceKind {
  /// An outside organisation, with a link.
  organisation,

  /// A speaking technique, described here.
  technique,
}

/// Where to read more.
class ChatResource {
  /// Creates a resource.
  const ChatResource({
    required this.id,
    required this.title,
    required this.kind,
    required this.description,
    required this.tags,
    required this.region,
    this.url,
  });

  /// Stable id used by [ChatTip.resourceIds].
  final String id;

  /// Name shown to the user.
  final String title;

  /// Organisation or technique.
  final ChatResourceKind kind;

  /// Web address, opened only when tapped; null for techniques.
  final Uri? url;

  /// What it is.
  final String description;

  /// Topics it covers.
  final List<String> tags;

  /// `uk`, `global` or `any`.
  final String region;
}

/// How to work on one measure.
class ChatTip {
  /// Creates a tip.
  const ChatTip({
    required this.id,
    required this.metric,
    required this.title,
    required this.how,
    required this.drill,
    required this.resourceIds,
  });

  /// Stable id used by priorities.
  final String id;

  /// Name of the measure (`MetricId` in the analysis).
  final String metric;

  /// Headline.
  final String title;

  /// What to change.
  final String how;

  /// An exercise.
  final String drill;

  /// Related [ChatResource.id]s.
  final List<String> resourceIds;
}

/// Everything in `assets/content/chat/`.
class ChatContent {
  /// Creates the content.
  const ChatContent({
    required this.categories,
    required this.topics,
    required this.tips,
    required this.resources,
  });

  /// Parses the three JSON files. Throws [FormatException] when one is not as
  /// expected.
  factory ChatContent.parse({
    required String topics,
    required String tips,
    required String resources,
  }) {
    try {
      final t = _versioned(topics);
      return ChatContent(
        categories: [
          for (final c in _objects(t['categories']))
            ChatCategory(id: c['id'] as String, title: c['title'] as String),
        ],
        topics: [
          for (final c in _objects(t['topics']))
            ChatTopic(
              id: c['id'] as String,
              category: c['category'] as String,
              title: c['title'] as String,
              opener: c['opener'] as String,
              brief: c['brief'] as String,
              followUps: _strings(c['followUps']),
            ),
        ],
        tips: [
          for (final c in _objects(_versioned(tips)['tips']))
            ChatTip(
              id: c['id'] as String,
              metric: c['metric'] as String,
              title: c['title'] as String,
              how: c['how'] as String,
              drill: c['drill'] as String,
              resourceIds: _strings(c['resourceIds']),
            ),
        ],
        resources: [
          for (final c in _objects(_versioned(resources)['resources']))
            ChatResource(
              id: c['id'] as String,
              title: c['title'] as String,
              kind: ChatResourceKind.values.byName(c['kind'] as String),
              url: c['url'] == null ? null : Uri.parse(c['url'] as String),
              description: c['description'] as String,
              tags: _strings(c['tags']),
              region: c['region'] as String,
            ),
        ],
      );
    } on FormatException {
      rethrow;
    } on Object catch (e) {
      // A missing field or a wrong type.
      throw FormatException('Bad chat content: $e');
    }
  }

  static Map<String, Object?> _versioned(String source) {
    final json = jsonDecode(source) as Map<String, Object?>;
    if (json['version'] != 1) {
      throw FormatException('Unknown chat content version ${json['version']}');
    }
    return json;
  }

  static List<Map<String, Object?>> _objects(Object? list) =>
      (list! as List<Object?>).cast<Map<String, Object?>>();

  static List<String> _strings(Object? list) =>
      List<String>.from(list! as List<Object?>);

  /// Topic groups, in display order.
  final List<ChatCategory> categories;

  /// Every topic.
  final List<ChatTopic> topics;

  /// One tip per measure.
  final List<ChatTip> tips;

  /// Links and techniques.
  final List<ChatResource> resources;

  /// The topics of the category [id], in file order.
  List<ChatTopic> topicsIn(String id) => [
    for (final t in topics)
      if (t.category == id) t,
  ];

  /// The topic [id], or null.
  ChatTopic? topic(String? id) => topics.where((t) => t.id == id).firstOrNull;

  /// The tip [id], or null.
  ChatTip? tip(String id) => tips.where((t) => t.id == id).firstOrNull;

  /// The resources of [tip], in its order; unknown ids are left out.
  List<ChatResource> resourcesFor(ChatTip tip) => [
    for (final id in tip.resourceIds) ...resources.where((r) => r.id == id),
  ];
}
