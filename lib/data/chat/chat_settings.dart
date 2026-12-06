import '../../engine/chat/llm/conversation_model.dart';
import '../coach/coach_store.dart';

/// Trailing silence that ends a turn, in milliseconds; 0 is off.
const List<int> autoFinishChoices = [0, 2000, 3000, 4000, 6000];

/// Questions per session.
const List<int> questionChoices = [3, 5, 8];

/// The Chat settings.
class ChatSettings {
  /// Creates settings.
  const ChatSettings({
    this.autoFinishMs = 3000,
    this.questions = 5,
    this.persona = Persona.boardMember,
    this.fluencyNotes = true,
    this.contentComment = false,
  });

  /// Reads stored settings; a missing or unknown value takes its default.
  factory ChatSettings.fromJson(Map<String, Object?> json) {
    final autoFinish = json['autoFinishMs'], questions = json['questions'];
    final notes = json['fluencyNotes'], comment = json['contentComment'];
    return ChatSettings(
      autoFinishMs: autoFinish is int && autoFinishChoices.contains(autoFinish)
          ? autoFinish
          : defaults.autoFinishMs,
      questions: questions is int && questionChoices.contains(questions)
          ? questions
          : defaults.questions,
      persona:
          Persona.values.where((p) => p.name == json['persona']).firstOrNull ??
          defaults.persona,
      fluencyNotes: notes is bool ? notes : defaults.fluencyNotes,
      contentComment: comment is bool ? comment : defaults.contentComment,
    );
  }

  /// 3 s, 5 questions, board member, notes on.
  static const defaults = ChatSettings();

  /// One of [autoFinishChoices].
  final int autoFinishMs;

  /// One of [questionChoices].
  final int questions;

  /// The partner last chosen.
  final Persona persona;

  /// Whether to show speech-pattern notes.
  final bool fluencyNotes;

  /// Whether a finished conversation with the model gets a short AI comment on what
  /// the answers said (shown once, never saved).
  final bool contentComment;

  /// A copy with the given fields replaced.
  ChatSettings copyWith({
    int? autoFinishMs,
    int? questions,
    Persona? persona,
    bool? fluencyNotes,
    bool? contentComment,
  }) => ChatSettings(
    autoFinishMs: autoFinishMs ?? this.autoFinishMs,
    questions: questions ?? this.questions,
    persona: persona ?? this.persona,
    fluencyNotes: fluencyNotes ?? this.fluencyNotes,
    contentComment: contentComment ?? this.contentComment,
  );

  /// For storage.
  Map<String, Object?> toJson() => {
    'autoFinishMs': autoFinishMs,
    'questions': questions,
    'persona': persona.name,
    'fluencyNotes': fluencyNotes,
    'contentComment': contentComment,
  };

  @override
  bool operator ==(Object other) =>
      other is ChatSettings &&
      other.autoFinishMs == autoFinishMs &&
      other.questions == questions &&
      other.persona == persona &&
      other.fluencyNotes == fluencyNotes &&
      other.contentComment == contentComment;

  @override
  int get hashCode => Object.hash(
    autoFinishMs,
    questions,
    persona,
    fluencyNotes,
    contentComment,
  );

  @override
  String toString() => 'ChatSettings(${toJson()})';
}

/// Loads and saves [ChatSettings] in the Chat store.
class ChatSettingsRepository {
  /// Stores in [store].
  ChatSettingsRepository(this._store);

  /// Store key.
  static const String key = 'settings';

  /// File name of the Chat store.
  static const String storeFileName = 'chat_store.json';

  final CoachStore _store;

  /// Tail of the queue of changes; each waits for the one before it.
  Future<void> _queue = Future<void>.value();

  Future<T> _enqueue<T>(Future<T> Function() action) {
    final next = _queue.then((_) => action());
    // A failed change must not stop later ones.
    _queue = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// The saved settings, or [ChatSettings.defaults].
  Future<ChatSettings> load() async {
    final json = await _store.read(key);
    return json == null ? ChatSettings.defaults : ChatSettings.fromJson(json);
  }

  /// Saves [settings].
  Future<void> save(ChatSettings settings) =>
      _store.write(key, settings.toJson());

  /// Loads, applies [change] and saves, after any change already under way, so
  /// that two quick changes cannot overwrite each other. Returns what was saved.
  Future<ChatSettings> update(ChatSettings Function(ChatSettings s) change) =>
      _enqueue(() async {
        final settings = change(await load());
        await save(settings);
        return settings;
      });

  /// Forgets every Chat setting, after any change already under way.
  Future<void> clear() => _enqueue(_store.clear);
}
