import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/chat/chat_providers.dart';
import '../../data/chat/chat_records.dart';
import '../../engine/chat/analysis/metrics.dart';
import 'chat_routes.dart';

/// "1 Dec 2026".
String chatDate(DateTime date) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

/// Pace and fillers of a saved session, from its metrics JSON.
String chatFigures(String metricsJson) {
  try {
    final m = SessionMetrics.fromJson(
      jsonDecode(metricsJson) as Map<String, dynamic>,
    );
    if (m.words == 0) return 'No words recognised';
    final pace = m.wpm == 0 ? 'Pace not measured' : '${m.wpm.round()} wpm';
    return '$pace · ${m.fillersPer100.toStringAsFixed(1)} fillers per 100 words';
  } on Object {
    // Unreadable, or saved by another version of the analysis.
    return 'No figures for this conversation';
  }
}

/// The past conversations, newest first; each opens its summary.
class ChatHistoryList extends ConsumerWidget {
  /// Creates the list.
  const ChatHistoryList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(chatHistoryProvider);
    return switch (history) {
      AsyncValue(:final List<ChatSessionRecord> value) =>
        value.isEmpty
            ? const Text('Your conversations will appear here.')
            : Column(
                children: [
                  for (final s in value)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.forum_outlined),
                      title: Text(s.topicTitle),
                      subtitle: Text(
                        '${chatDate(s.startedAt)}\n${chatFigures(s.metricsJson)}',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push(chatSummaryPath(s.id!)),
                    ),
                ],
              ),
      AsyncValue(error: != null, isLoading: false) => Row(
        children: [
          const Expanded(child: Text("Past conversations couldn't be loaded.")),
          TextButton(
            onPressed: () => ref.invalidate(chatHistoryProvider),
            child: const Text('Try again'),
          ),
        ],
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
