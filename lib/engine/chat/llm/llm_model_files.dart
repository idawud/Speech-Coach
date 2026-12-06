/// Where the downloaded conversation model is.
library;

import 'dart:io';

import '../models/chat_model_store.dart';
import '../models/file_chat_model_store.dart';

/// Id of the conversation model, as in `assets/models/chat_manifest.json`.
const String llmModelId = 'qwen2.5-1.5b-instruct-q4_k_m';

/// The `.gguf` file of the downloaded conversation model, or null when it is not
/// (completely) on the phone.
Future<String?> locateLlmModel(FileChatModelStore store) async {
  final folder = await store.modelDirectory(ChatModelKind.llm);
  if (folder == null) return null;
  await for (final entity in folder.list()) {
    if (entity is File && entity.path.endsWith('.gguf')) return entity.path;
  }
  return null;
}
