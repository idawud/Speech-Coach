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
  ref.onDispose(repo.close);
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

/// Ticks after every Chat write.
final chatChangesProvider = StreamProvider<void>(
  (ref) => ref.watch(chatRepositoryProvider).changes,
);

/// The saved conversations, newest first, refreshed after every write.
final chatHistoryProvider = FutureProvider<List<ChatSessionRecord>>((ref) {
  ref.watch(chatChangesProvider);
  return ref.watch(chatRepositoryProvider).sessions();
}, retry: (_, _) => null);
