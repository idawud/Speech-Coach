import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../coach/coach_store.dart';
import 'chat_records.dart';
import 'chat_repository.dart';
import 'chat_settings.dart';
import 'drift_chat_repository.dart';

/// Saved conversations: `chat.sqlite`, opened on first use (in memory with fakes).
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  final repo = useFakes ? InMemoryChatRepository() : DriftChatRepository.open();
  ref.onDispose(() => repo.close().ignore());
  return repo;
});

/// The Chat feature's own store file (in memory with fakes).
final chatStoreProvider = Provider<CoachStore>(
  (ref) => useFakes
      ? InMemoryCoachStore()
      : JsonFileCoachStore(fileName: ChatSettingsRepository.storeFileName),
);

/// Chat settings storage.
final chatSettingsRepositoryProvider = Provider<ChatSettingsRepository>(
  (ref) => ChatSettingsRepository(ref.watch(chatStoreProvider)),
);

/// The saved Chat settings.
final chatSettingsProvider = FutureProvider<ChatSettings>(
  (ref) => ref.watch(chatSettingsRepositoryProvider).load(),
  retry: (_, _) => null,
);

/// The saved conversations, newest first, refreshed after every write.
final chatHistoryProvider = FutureProvider<List<ChatSessionRecord>>((ref) {
  final repo = ref.watch(chatRepositoryProvider);
  // Not a watched stream provider: two ticks in a row are equal values, which
  // would not rebuild this a second time.
  final changes = repo.changes.listen((_) => ref.invalidateSelf());
  ref.onDispose(changes.cancel);
  return repo.sessions();
}, retry: (_, _) => null);
