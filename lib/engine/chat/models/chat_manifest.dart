/// `assets/models/chat_manifest.json`: the files of the optional Chat models. Written
/// by `tools/models/chat/fetch.py`. Pure Dart.
library;

import 'dart:convert';

import '../../runtime/model_manifest.dart';
import 'chat_model_store.dart';

/// Asset key of the manifest.
const String chatManifestAsset = 'assets/models/chat_manifest.json';

/// The files of one Chat model.
class ChatModelManifest {
  /// Creates the manifest of [model] and its [files].
  const ChatModelManifest({required this.model, required this.files});

  /// Stable id of the model, e.g. `moonshine-base-en-int8`.
  final String model;

  /// Files to download. Their tier is `full` only because [ModelFileEntry], made
  /// for the accent models, needs one; nothing reads it.
  final List<ModelFileEntry> files;

  /// Total bytes.
  int get totalBytes => files.fold(0, (sum, f) => sum + f.size);
}

/// The parsed manifest: at most one model per [ChatModelKind].
class ChatManifest {
  /// Creates a manifest.
  const ChatManifest(this.models);

  /// Parses the manifest text. Throws [FormatException] when it is not as expected:
  /// an unknown kind, two models of one kind, a bad checksum, a file name with a
  /// folder in it or an address that is not HTTPS.
  factory ChatManifest.parse(String source) {
    try {
      final json = jsonDecode(source) as Map<String, dynamic>;
      final files = <ChatModelKind, List<ModelFileEntry>>{};
      final ids = <ChatModelKind, String>{};
      for (final raw in json['files'] as List<dynamic>) {
        final entry = raw as Map<String, dynamic>;
        final kind = ChatModelKind.values.byName(entry['kind'] as String);
        final model = entry['model'] as String;
        if (ids.putIfAbsent(kind, () => model) != model) {
          throw FormatException('Two ${kind.name} models');
        }
        final file = ModelFileEntry.fromJson({...entry, 'tier': 'full'});
        if (file.name != file.basename ||
            file.name.contains(r'\') ||
            file.name.startsWith('.')) {
          throw FormatException('Bad file name ${file.name}');
        }
        if (Uri.parse(file.url).scheme != 'https') {
          throw FormatException('Not an HTTPS address: ${file.url}');
        }
        (files[kind] ??= []).add(file);
      }
      return ChatManifest({
        for (final MapEntry(key: kind, value: list) in files.entries)
          kind: ChatModelManifest(model: ids[kind]!, files: list),
      });
    } on FormatException {
      rethrow;
    } on Object catch (e) {
      throw FormatException('Bad chat manifest: $e');
    }
  }

  /// No models.
  static const empty = ChatManifest({});

  /// The model of each kind that has one.
  final Map<ChatModelKind, ChatModelManifest> models;
}
