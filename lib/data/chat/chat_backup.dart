/// Chat conversations inside the progress export file.
///
/// The progress repository (frozen contract) knows nothing about Chat, so the
/// layer that owns export and import (Settings) calls these functions around it.
/// The file gets one extra key, `chat` (also declared on `ProgressBackup`).
/// Only text and figures are written: no audio and no file paths.
library;

import 'dart:convert';

import '../../engine/chat/llm/conversation_model.dart';
import 'chat_records.dart';
import 'chat_repository.dart';

/// One conversation with its turns.
typedef ChatSessionWithTurns = (ChatSessionRecord, List<ChatTurnRecord>);

/// Reading and writing the `chat` section.
abstract final class ChatBackup {
  /// Version of the `chat` section. A newer section is ignored by this app.
  static const int version = 1;

  /// Most conversations accepted from one file (a guard against absurd files).
  static const int maxSessions = 100000;

  /// Adds the conversations of [repo] to the progress export [progressJson].
  static Future<String> addTo(String progressJson, ChatRepository repo) async {
    final decoded = jsonDecode(progressJson) as Map<String, dynamic>;
    decoded['chat'] = await export(repo);
    return jsonEncode(decoded);
  }

  /// Every conversation, oldest first, as the `chat` section.
  static Future<Map<String, dynamic>> export(ChatRepository repo) async {
    final records = await repo.sessions(limit: 1 << 30);
    final sessions = <Map<String, dynamic>>[];
    for (final record in records.reversed) {
      final turns = await repo.turns(record.id!);
      sessions.add(_sessionToJson(record, turns));
    }
    return {'version': version, 'sessions': sessions};
  }

  /// The conversations in [progressJson], oldest first, validated. Null when the
  /// file has no usable `chat` section (an old file, or one from a newer app): Chat
  /// data is then left alone. Throws [FormatException] for a section that is
  /// there but wrong, before anything is changed.
  static List<ChatSessionWithTurns>? parse(String progressJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(progressJson);
    } on FormatException {
      return null; // the progress parser reports this one
    }
    if (decoded is! Map<String, dynamic>) return null;
    final section = decoded['chat'];
    if (section == null) return null;
    if (section is! Map<String, dynamic>) _bad('chat is not an object');
    final v = section['version'];
    if (v is! int) _bad('chat version');
    if (v > version) return null; // from a newer app: ignored
    if (v < 1) _bad('chat version');
    final list = section['sessions'];
    if (list is! List) _bad('chat sessions');
    if (list.length > maxSessions) _bad('too many conversations');
    final sessions = [
      for (final item in list)
        if (item is Map<String, dynamic>)
          _sessionFromJson(item)
        else
          _bad('a conversation is not an object'),
    ];
    sessions.sort((a, b) => a.$1.startedAt.compareTo(b.$1.startedAt));
    return sessions;
  }

  /// Replaces the saved conversations with those in [progressJson], if it has any
  /// section for them. Returns the previous conversations (to put back if a later
  /// step fails), or null when nothing was changed.
  static Future<List<ChatSessionWithTurns>?> apply(
    List<ChatSessionWithTurns>? parsed,
    ChatRepository repo,
  ) async {
    if (parsed == null) return null;
    final previous = <ChatSessionWithTurns>[];
    for (final record in (await repo.sessions(limit: 1 << 30)).reversed) {
      previous.add((record, await repo.turns(record.id!)));
    }
    await repo.replaceAll(parsed);
    return previous;
  }

  static Never _bad(String what) =>
      throw FormatException('Invalid backup: $what');

  static Map<String, dynamic> _sessionToJson(
    ChatSessionRecord s,
    List<ChatTurnRecord> turns,
  ) => {
    'startedAt': s.startedAt.toUtc().toIso8601String(),
    'endedAt': s.endedAt.toUtc().toIso8601String(),
    'topicId': s.topicId,
    'topicTitle': s.topicTitle,
    'persona': s.persona.name,
    'mode': s.mode.name,
    'llmModelId': s.llmModelId,
    'asrModelId': s.asrModelId,
    'metricsJson': s.metricsJson,
    'flagsJson': s.flagsJson,
    'analysisVersion': s.analysisVersion,
    'turns': [
      for (final t in turns)
        {
          'role': t.role.name,
          'body': t.body,
          'offsetMs': t.offsetMs,
          'durationMs': t.durationMs,
          'regionsJson': t.regionsJson,
          'metricsJson': t.metricsJson,
        },
    ],
  };

  static ChatSessionWithTurns _sessionFromJson(Map<String, dynamic> j) {
    final turns = j['turns'];
    if (turns is! List) _bad('turns');
    return (
      ChatSessionRecord(
        startedAt: _date(j['startedAt']),
        endedAt: _date(j['endedAt']),
        topicId: _optString(j['topicId']),
        topicTitle: _string(j['topicTitle']),
        persona: _enum(Persona.values, j['persona']),
        mode: _enum(ChatMode.values, j['mode']),
        llmModelId: _optString(j['llmModelId']),
        asrModelId: _string(j['asrModelId']),
        metricsJson: _json(j['metricsJson']),
        flagsJson: _optJson(j['flagsJson']),
        analysisVersion: _int(j['analysisVersion']),
      ),
      [
        for (final t in turns)
          if (t is Map<String, dynamic>)
            ChatTurnRecord(
              role: _enum(ChatRole.values, t['role']),
              body: _string(t['body']),
              offsetMs: _int(t['offsetMs']),
              durationMs: _int(t['durationMs']),
              regionsJson: _optJson(t['regionsJson']),
              metricsJson: _optJson(t['metricsJson']),
            )
          else
            _bad('a turn is not an object'),
      ],
    );
  }

  static DateTime _date(Object? v) {
    final parsed = v is String ? DateTime.tryParse(v) : null;
    return parsed ?? _bad('a date');
  }

  static String _string(Object? v) => v is String ? v : _bad('a text');

  static String? _optString(Object? v) => v == null ? null : _string(v);

  static int _int(Object? v) => v is int && v >= 0 ? v : _bad('a number');

  static T _enum<T extends Enum>(List<T> values, Object? v) {
    for (final e in values) {
      if (e.name == v) return e;
    }
    return _bad('an unknown value');
  }

  /// A text that must itself be JSON (the figures are kept as JSON text).
  static String _json(Object? v) {
    final s = _string(v);
    try {
      jsonDecode(s);
    } on FormatException {
      _bad('figures are not JSON');
    }
    return s;
  }

  static String? _optJson(Object? v) => v == null ? null : _json(v);
}
