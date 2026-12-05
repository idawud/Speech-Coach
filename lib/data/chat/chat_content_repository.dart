import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'chat_content.dart';

/// Loads the Chat content.
abstract interface class ChatContentRepository {
  /// The content. Throws when it cannot be read.
  Future<ChatContent> load();
}

/// The content bundled with the app, read once. A failed load is tried again on the
/// next call.
class BundledChatContentRepository implements ChatContentRepository {
  /// Reads from [bundle] (defaults to [rootBundle]).
  BundledChatContentRepository({this._bundle});

  /// Asset paths.
  static const topicsAsset = 'assets/content/chat/topics.v1.json',
      tipsAsset = 'assets/content/chat/tips.v1.json',
      resourcesAsset = 'assets/content/chat/resources.v1.json';

  final AssetBundle? _bundle;
  Future<ChatContent>? _loaded;

  @override
  Future<ChatContent> load() => _loaded ??= _read();

  Future<ChatContent> _read() async {
    try {
      return ChatContent.parse(
        topics: await _text(topicsAsset),
        tips: await _text(tipsAsset),
        resources: await _text(resourcesAsset),
      );
    } catch (_) {
      _loaded = null;
      rethrow;
    }
  }

  // Not `loadString`, which moves large files to another isolate.
  Future<String> _text(String asset) async {
    final data = await (_bundle ?? rootBundle).load(asset);
    return utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }
}

/// Content already in memory (tests and previews).
class InMemoryChatContentRepository implements ChatContentRepository {
  /// Serves [content].
  InMemoryChatContentRepository(this.content);

  /// The content served.
  final ChatContent content;

  @override
  Future<ChatContent> load() async => content;
}

/// The content repository. Tests override it with [InMemoryChatContentRepository].
final chatContentRepositoryProvider = Provider<ChatContentRepository>(
  (ref) => BundledChatContentRepository(),
);

/// The loaded content. A load error is shown with "Try again", not retried silently.
final chatContentProvider = FutureProvider<ChatContent>(
  (ref) => ref.watch(chatContentRepositoryProvider).load(),
  retry: (_, _) => null,
);
