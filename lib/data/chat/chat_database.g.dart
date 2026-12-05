// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chat_database.dart';

// ignore_for_file: type=lint
class $ChatSessionsTable extends ChatSessions
    with TableInfo<$ChatSessionsTable, ChatSessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChatSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> startedAt =
      GeneratedColumn<int>(
        'started_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ChatSessionsTable.$converterstartedAt);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, int> endedAt =
      GeneratedColumn<int>(
        'ended_at',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ChatSessionsTable.$converterendedAt);
  static const VerificationMeta _topicIdMeta = const VerificationMeta(
    'topicId',
  );
  @override
  late final GeneratedColumn<String> topicId = GeneratedColumn<String>(
    'topic_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _topicTitleMeta = const VerificationMeta(
    'topicTitle',
  );
  @override
  late final GeneratedColumn<String> topicTitle = GeneratedColumn<String>(
    'topic_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Persona, String> persona =
      GeneratedColumn<String>(
        'persona',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Persona>($ChatSessionsTable.$converterpersona);
  @override
  late final GeneratedColumnWithTypeConverter<ChatMode, String> mode =
      GeneratedColumn<String>(
        'mode',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ChatMode>($ChatSessionsTable.$convertermode);
  static const VerificationMeta _llmModelIdMeta = const VerificationMeta(
    'llmModelId',
  );
  @override
  late final GeneratedColumn<String> llmModelId = GeneratedColumn<String>(
    'llm_model_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _asrModelIdMeta = const VerificationMeta(
    'asrModelId',
  );
  @override
  late final GeneratedColumn<String> asrModelId = GeneratedColumn<String>(
    'asr_model_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metricsJsonMeta = const VerificationMeta(
    'metricsJson',
  );
  @override
  late final GeneratedColumn<String> metricsJson = GeneratedColumn<String>(
    'metrics_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _flagsJsonMeta = const VerificationMeta(
    'flagsJson',
  );
  @override
  late final GeneratedColumn<String> flagsJson = GeneratedColumn<String>(
    'flags_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _analysisVersionMeta = const VerificationMeta(
    'analysisVersion',
  );
  @override
  late final GeneratedColumn<int> analysisVersion = GeneratedColumn<int>(
    'analysis_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    startedAt,
    endedAt,
    topicId,
    topicTitle,
    persona,
    mode,
    llmModelId,
    asrModelId,
    metricsJson,
    flagsJson,
    analysisVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chat_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChatSessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('topic_id')) {
      context.handle(
        _topicIdMeta,
        topicId.isAcceptableOrUnknown(data['topic_id']!, _topicIdMeta),
      );
    }
    if (data.containsKey('topic_title')) {
      context.handle(
        _topicTitleMeta,
        topicTitle.isAcceptableOrUnknown(data['topic_title']!, _topicTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_topicTitleMeta);
    }
    if (data.containsKey('llm_model_id')) {
      context.handle(
        _llmModelIdMeta,
        llmModelId.isAcceptableOrUnknown(
          data['llm_model_id']!,
          _llmModelIdMeta,
        ),
      );
    }
    if (data.containsKey('asr_model_id')) {
      context.handle(
        _asrModelIdMeta,
        asrModelId.isAcceptableOrUnknown(
          data['asr_model_id']!,
          _asrModelIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_asrModelIdMeta);
    }
    if (data.containsKey('metrics_json')) {
      context.handle(
        _metricsJsonMeta,
        metricsJson.isAcceptableOrUnknown(
          data['metrics_json']!,
          _metricsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_metricsJsonMeta);
    }
    if (data.containsKey('flags_json')) {
      context.handle(
        _flagsJsonMeta,
        flagsJson.isAcceptableOrUnknown(data['flags_json']!, _flagsJsonMeta),
      );
    }
    if (data.containsKey('analysis_version')) {
      context.handle(
        _analysisVersionMeta,
        analysisVersion.isAcceptableOrUnknown(
          data['analysis_version']!,
          _analysisVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_analysisVersionMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChatSessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChatSessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      startedAt: $ChatSessionsTable.$converterstartedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}started_at'],
        )!,
      ),
      endedAt: $ChatSessionsTable.$converterendedAt.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.int,
          data['${effectivePrefix}ended_at'],
        )!,
      ),
      topicId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}topic_id'],
      ),
      topicTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}topic_title'],
      )!,
      persona: $ChatSessionsTable.$converterpersona.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}persona'],
        )!,
      ),
      mode: $ChatSessionsTable.$convertermode.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}mode'],
        )!,
      ),
      llmModelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}llm_model_id'],
      ),
      asrModelId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}asr_model_id'],
      )!,
      metricsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metrics_json'],
      )!,
      flagsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}flags_json'],
      ),
      analysisVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}analysis_version'],
      )!,
    );
  }

  @override
  $ChatSessionsTable createAlias(String alias) {
    return $ChatSessionsTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, int> $converterstartedAt =
      const DateTimeCodec();
  static TypeConverter<DateTime, int> $converterendedAt = const DateTimeCodec();
  static JsonTypeConverter2<Persona, String, String> $converterpersona =
      const EnumNameConverter<Persona>(Persona.values);
  static JsonTypeConverter2<ChatMode, String, String> $convertermode =
      const EnumNameConverter<ChatMode>(ChatMode.values);
}

class ChatSessionRow extends DataClass implements Insertable<ChatSessionRow> {
  final int id;
  final DateTime startedAt;
  final DateTime endedAt;
  final String? topicId;
  final String topicTitle;
  final Persona persona;
  final ChatMode mode;
  final String? llmModelId;
  final String asrModelId;
  final String metricsJson;
  final String? flagsJson;
  final int analysisVersion;
  const ChatSessionRow({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    this.topicId,
    required this.topicTitle,
    required this.persona,
    required this.mode,
    this.llmModelId,
    required this.asrModelId,
    required this.metricsJson,
    this.flagsJson,
    required this.analysisVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    {
      map['started_at'] = Variable<int>(
        $ChatSessionsTable.$converterstartedAt.toSql(startedAt),
      );
    }
    {
      map['ended_at'] = Variable<int>(
        $ChatSessionsTable.$converterendedAt.toSql(endedAt),
      );
    }
    if (!nullToAbsent || topicId != null) {
      map['topic_id'] = Variable<String>(topicId);
    }
    map['topic_title'] = Variable<String>(topicTitle);
    {
      map['persona'] = Variable<String>(
        $ChatSessionsTable.$converterpersona.toSql(persona),
      );
    }
    {
      map['mode'] = Variable<String>(
        $ChatSessionsTable.$convertermode.toSql(mode),
      );
    }
    if (!nullToAbsent || llmModelId != null) {
      map['llm_model_id'] = Variable<String>(llmModelId);
    }
    map['asr_model_id'] = Variable<String>(asrModelId);
    map['metrics_json'] = Variable<String>(metricsJson);
    if (!nullToAbsent || flagsJson != null) {
      map['flags_json'] = Variable<String>(flagsJson);
    }
    map['analysis_version'] = Variable<int>(analysisVersion);
    return map;
  }

  ChatSessionsCompanion toCompanion(bool nullToAbsent) {
    return ChatSessionsCompanion(
      id: Value(id),
      startedAt: Value(startedAt),
      endedAt: Value(endedAt),
      topicId: topicId == null && nullToAbsent
          ? const Value.absent()
          : Value(topicId),
      topicTitle: Value(topicTitle),
      persona: Value(persona),
      mode: Value(mode),
      llmModelId: llmModelId == null && nullToAbsent
          ? const Value.absent()
          : Value(llmModelId),
      asrModelId: Value(asrModelId),
      metricsJson: Value(metricsJson),
      flagsJson: flagsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(flagsJson),
      analysisVersion: Value(analysisVersion),
    );
  }

  factory ChatSessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChatSessionRow(
      id: serializer.fromJson<int>(json['id']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime>(json['endedAt']),
      topicId: serializer.fromJson<String?>(json['topicId']),
      topicTitle: serializer.fromJson<String>(json['topicTitle']),
      persona: $ChatSessionsTable.$converterpersona.fromJson(
        serializer.fromJson<String>(json['persona']),
      ),
      mode: $ChatSessionsTable.$convertermode.fromJson(
        serializer.fromJson<String>(json['mode']),
      ),
      llmModelId: serializer.fromJson<String?>(json['llmModelId']),
      asrModelId: serializer.fromJson<String>(json['asrModelId']),
      metricsJson: serializer.fromJson<String>(json['metricsJson']),
      flagsJson: serializer.fromJson<String?>(json['flagsJson']),
      analysisVersion: serializer.fromJson<int>(json['analysisVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime>(endedAt),
      'topicId': serializer.toJson<String?>(topicId),
      'topicTitle': serializer.toJson<String>(topicTitle),
      'persona': serializer.toJson<String>(
        $ChatSessionsTable.$converterpersona.toJson(persona),
      ),
      'mode': serializer.toJson<String>(
        $ChatSessionsTable.$convertermode.toJson(mode),
      ),
      'llmModelId': serializer.toJson<String?>(llmModelId),
      'asrModelId': serializer.toJson<String>(asrModelId),
      'metricsJson': serializer.toJson<String>(metricsJson),
      'flagsJson': serializer.toJson<String?>(flagsJson),
      'analysisVersion': serializer.toJson<int>(analysisVersion),
    };
  }

  ChatSessionRow copyWith({
    int? id,
    DateTime? startedAt,
    DateTime? endedAt,
    Value<String?> topicId = const Value.absent(),
    String? topicTitle,
    Persona? persona,
    ChatMode? mode,
    Value<String?> llmModelId = const Value.absent(),
    String? asrModelId,
    String? metricsJson,
    Value<String?> flagsJson = const Value.absent(),
    int? analysisVersion,
  }) => ChatSessionRow(
    id: id ?? this.id,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt ?? this.endedAt,
    topicId: topicId.present ? topicId.value : this.topicId,
    topicTitle: topicTitle ?? this.topicTitle,
    persona: persona ?? this.persona,
    mode: mode ?? this.mode,
    llmModelId: llmModelId.present ? llmModelId.value : this.llmModelId,
    asrModelId: asrModelId ?? this.asrModelId,
    metricsJson: metricsJson ?? this.metricsJson,
    flagsJson: flagsJson.present ? flagsJson.value : this.flagsJson,
    analysisVersion: analysisVersion ?? this.analysisVersion,
  );
  ChatSessionRow copyWithCompanion(ChatSessionsCompanion data) {
    return ChatSessionRow(
      id: data.id.present ? data.id.value : this.id,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      topicId: data.topicId.present ? data.topicId.value : this.topicId,
      topicTitle: data.topicTitle.present
          ? data.topicTitle.value
          : this.topicTitle,
      persona: data.persona.present ? data.persona.value : this.persona,
      mode: data.mode.present ? data.mode.value : this.mode,
      llmModelId: data.llmModelId.present
          ? data.llmModelId.value
          : this.llmModelId,
      asrModelId: data.asrModelId.present
          ? data.asrModelId.value
          : this.asrModelId,
      metricsJson: data.metricsJson.present
          ? data.metricsJson.value
          : this.metricsJson,
      flagsJson: data.flagsJson.present ? data.flagsJson.value : this.flagsJson,
      analysisVersion: data.analysisVersion.present
          ? data.analysisVersion.value
          : this.analysisVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChatSessionRow(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('topicId: $topicId, ')
          ..write('topicTitle: $topicTitle, ')
          ..write('persona: $persona, ')
          ..write('mode: $mode, ')
          ..write('llmModelId: $llmModelId, ')
          ..write('asrModelId: $asrModelId, ')
          ..write('metricsJson: $metricsJson, ')
          ..write('flagsJson: $flagsJson, ')
          ..write('analysisVersion: $analysisVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    startedAt,
    endedAt,
    topicId,
    topicTitle,
    persona,
    mode,
    llmModelId,
    asrModelId,
    metricsJson,
    flagsJson,
    analysisVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChatSessionRow &&
          other.id == this.id &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.topicId == this.topicId &&
          other.topicTitle == this.topicTitle &&
          other.persona == this.persona &&
          other.mode == this.mode &&
          other.llmModelId == this.llmModelId &&
          other.asrModelId == this.asrModelId &&
          other.metricsJson == this.metricsJson &&
          other.flagsJson == this.flagsJson &&
          other.analysisVersion == this.analysisVersion);
}

class ChatSessionsCompanion extends UpdateCompanion<ChatSessionRow> {
  final Value<int> id;
  final Value<DateTime> startedAt;
  final Value<DateTime> endedAt;
  final Value<String?> topicId;
  final Value<String> topicTitle;
  final Value<Persona> persona;
  final Value<ChatMode> mode;
  final Value<String?> llmModelId;
  final Value<String> asrModelId;
  final Value<String> metricsJson;
  final Value<String?> flagsJson;
  final Value<int> analysisVersion;
  const ChatSessionsCompanion({
    this.id = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.topicId = const Value.absent(),
    this.topicTitle = const Value.absent(),
    this.persona = const Value.absent(),
    this.mode = const Value.absent(),
    this.llmModelId = const Value.absent(),
    this.asrModelId = const Value.absent(),
    this.metricsJson = const Value.absent(),
    this.flagsJson = const Value.absent(),
    this.analysisVersion = const Value.absent(),
  });
  ChatSessionsCompanion.insert({
    this.id = const Value.absent(),
    required DateTime startedAt,
    required DateTime endedAt,
    this.topicId = const Value.absent(),
    required String topicTitle,
    required Persona persona,
    required ChatMode mode,
    this.llmModelId = const Value.absent(),
    required String asrModelId,
    required String metricsJson,
    this.flagsJson = const Value.absent(),
    required int analysisVersion,
  }) : startedAt = Value(startedAt),
       endedAt = Value(endedAt),
       topicTitle = Value(topicTitle),
       persona = Value(persona),
       mode = Value(mode),
       asrModelId = Value(asrModelId),
       metricsJson = Value(metricsJson),
       analysisVersion = Value(analysisVersion);
  static Insertable<ChatSessionRow> custom({
    Expression<int>? id,
    Expression<int>? startedAt,
    Expression<int>? endedAt,
    Expression<String>? topicId,
    Expression<String>? topicTitle,
    Expression<String>? persona,
    Expression<String>? mode,
    Expression<String>? llmModelId,
    Expression<String>? asrModelId,
    Expression<String>? metricsJson,
    Expression<String>? flagsJson,
    Expression<int>? analysisVersion,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (topicId != null) 'topic_id': topicId,
      if (topicTitle != null) 'topic_title': topicTitle,
      if (persona != null) 'persona': persona,
      if (mode != null) 'mode': mode,
      if (llmModelId != null) 'llm_model_id': llmModelId,
      if (asrModelId != null) 'asr_model_id': asrModelId,
      if (metricsJson != null) 'metrics_json': metricsJson,
      if (flagsJson != null) 'flags_json': flagsJson,
      if (analysisVersion != null) 'analysis_version': analysisVersion,
    });
  }

  ChatSessionsCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? startedAt,
    Value<DateTime>? endedAt,
    Value<String?>? topicId,
    Value<String>? topicTitle,
    Value<Persona>? persona,
    Value<ChatMode>? mode,
    Value<String?>? llmModelId,
    Value<String>? asrModelId,
    Value<String>? metricsJson,
    Value<String?>? flagsJson,
    Value<int>? analysisVersion,
  }) {
    return ChatSessionsCompanion(
      id: id ?? this.id,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      topicId: topicId ?? this.topicId,
      topicTitle: topicTitle ?? this.topicTitle,
      persona: persona ?? this.persona,
      mode: mode ?? this.mode,
      llmModelId: llmModelId ?? this.llmModelId,
      asrModelId: asrModelId ?? this.asrModelId,
      metricsJson: metricsJson ?? this.metricsJson,
      flagsJson: flagsJson ?? this.flagsJson,
      analysisVersion: analysisVersion ?? this.analysisVersion,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<int>(
        $ChatSessionsTable.$converterstartedAt.toSql(startedAt.value),
      );
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<int>(
        $ChatSessionsTable.$converterendedAt.toSql(endedAt.value),
      );
    }
    if (topicId.present) {
      map['topic_id'] = Variable<String>(topicId.value);
    }
    if (topicTitle.present) {
      map['topic_title'] = Variable<String>(topicTitle.value);
    }
    if (persona.present) {
      map['persona'] = Variable<String>(
        $ChatSessionsTable.$converterpersona.toSql(persona.value),
      );
    }
    if (mode.present) {
      map['mode'] = Variable<String>(
        $ChatSessionsTable.$convertermode.toSql(mode.value),
      );
    }
    if (llmModelId.present) {
      map['llm_model_id'] = Variable<String>(llmModelId.value);
    }
    if (asrModelId.present) {
      map['asr_model_id'] = Variable<String>(asrModelId.value);
    }
    if (metricsJson.present) {
      map['metrics_json'] = Variable<String>(metricsJson.value);
    }
    if (flagsJson.present) {
      map['flags_json'] = Variable<String>(flagsJson.value);
    }
    if (analysisVersion.present) {
      map['analysis_version'] = Variable<int>(analysisVersion.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChatSessionsCompanion(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('topicId: $topicId, ')
          ..write('topicTitle: $topicTitle, ')
          ..write('persona: $persona, ')
          ..write('mode: $mode, ')
          ..write('llmModelId: $llmModelId, ')
          ..write('asrModelId: $asrModelId, ')
          ..write('metricsJson: $metricsJson, ')
          ..write('flagsJson: $flagsJson, ')
          ..write('analysisVersion: $analysisVersion')
          ..write(')'))
        .toString();
  }
}

class $ChatTurnsTable extends ChatTurns
    with TableInfo<$ChatTurnsTable, ChatTurnRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChatTurnsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES chat_sessions (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _idxMeta = const VerificationMeta('idx');
  @override
  late final GeneratedColumn<int> idx = GeneratedColumn<int>(
    'idx',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ChatRole, String> role =
      GeneratedColumn<String>(
        'role',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ChatRole>($ChatTurnsTable.$converterrole);
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _offsetMsMeta = const VerificationMeta(
    'offsetMs',
  );
  @override
  late final GeneratedColumn<int> offsetMs = GeneratedColumn<int>(
    'offset_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _regionsJsonMeta = const VerificationMeta(
    'regionsJson',
  );
  @override
  late final GeneratedColumn<String> regionsJson = GeneratedColumn<String>(
    'regions_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metricsJsonMeta = const VerificationMeta(
    'metricsJson',
  );
  @override
  late final GeneratedColumn<String> metricsJson = GeneratedColumn<String>(
    'metrics_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    idx,
    role,
    body,
    offsetMs,
    durationMs,
    regionsJson,
    metricsJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chat_turns';
  @override
  VerificationContext validateIntegrity(
    Insertable<ChatTurnRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('idx')) {
      context.handle(
        _idxMeta,
        idx.isAcceptableOrUnknown(data['idx']!, _idxMeta),
      );
    } else if (isInserting) {
      context.missing(_idxMeta);
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('offset_ms')) {
      context.handle(
        _offsetMsMeta,
        offsetMs.isAcceptableOrUnknown(data['offset_ms']!, _offsetMsMeta),
      );
    } else if (isInserting) {
      context.missing(_offsetMsMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    } else if (isInserting) {
      context.missing(_durationMsMeta);
    }
    if (data.containsKey('regions_json')) {
      context.handle(
        _regionsJsonMeta,
        regionsJson.isAcceptableOrUnknown(
          data['regions_json']!,
          _regionsJsonMeta,
        ),
      );
    }
    if (data.containsKey('metrics_json')) {
      context.handle(
        _metricsJsonMeta,
        metricsJson.isAcceptableOrUnknown(
          data['metrics_json']!,
          _metricsJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ChatTurnRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChatTurnRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      idx: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}idx'],
      )!,
      role: $ChatTurnsTable.$converterrole.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}role'],
        )!,
      ),
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      offsetMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}offset_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      regionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}regions_json'],
      ),
      metricsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metrics_json'],
      ),
    );
  }

  @override
  $ChatTurnsTable createAlias(String alias) {
    return $ChatTurnsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ChatRole, String, String> $converterrole =
      const EnumNameConverter<ChatRole>(ChatRole.values);
}

class ChatTurnRow extends DataClass implements Insertable<ChatTurnRow> {
  final int id;
  final int sessionId;
  final int idx;
  final ChatRole role;
  final String body;
  final int offsetMs;
  final int durationMs;
  final String? regionsJson;
  final String? metricsJson;
  const ChatTurnRow({
    required this.id,
    required this.sessionId,
    required this.idx,
    required this.role,
    required this.body,
    required this.offsetMs,
    required this.durationMs,
    this.regionsJson,
    this.metricsJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['session_id'] = Variable<int>(sessionId);
    map['idx'] = Variable<int>(idx);
    {
      map['role'] = Variable<String>(
        $ChatTurnsTable.$converterrole.toSql(role),
      );
    }
    map['body'] = Variable<String>(body);
    map['offset_ms'] = Variable<int>(offsetMs);
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || regionsJson != null) {
      map['regions_json'] = Variable<String>(regionsJson);
    }
    if (!nullToAbsent || metricsJson != null) {
      map['metrics_json'] = Variable<String>(metricsJson);
    }
    return map;
  }

  ChatTurnsCompanion toCompanion(bool nullToAbsent) {
    return ChatTurnsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      idx: Value(idx),
      role: Value(role),
      body: Value(body),
      offsetMs: Value(offsetMs),
      durationMs: Value(durationMs),
      regionsJson: regionsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(regionsJson),
      metricsJson: metricsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(metricsJson),
    );
  }

  factory ChatTurnRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChatTurnRow(
      id: serializer.fromJson<int>(json['id']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      idx: serializer.fromJson<int>(json['idx']),
      role: $ChatTurnsTable.$converterrole.fromJson(
        serializer.fromJson<String>(json['role']),
      ),
      body: serializer.fromJson<String>(json['body']),
      offsetMs: serializer.fromJson<int>(json['offsetMs']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      regionsJson: serializer.fromJson<String?>(json['regionsJson']),
      metricsJson: serializer.fromJson<String?>(json['metricsJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sessionId': serializer.toJson<int>(sessionId),
      'idx': serializer.toJson<int>(idx),
      'role': serializer.toJson<String>(
        $ChatTurnsTable.$converterrole.toJson(role),
      ),
      'body': serializer.toJson<String>(body),
      'offsetMs': serializer.toJson<int>(offsetMs),
      'durationMs': serializer.toJson<int>(durationMs),
      'regionsJson': serializer.toJson<String?>(regionsJson),
      'metricsJson': serializer.toJson<String?>(metricsJson),
    };
  }

  ChatTurnRow copyWith({
    int? id,
    int? sessionId,
    int? idx,
    ChatRole? role,
    String? body,
    int? offsetMs,
    int? durationMs,
    Value<String?> regionsJson = const Value.absent(),
    Value<String?> metricsJson = const Value.absent(),
  }) => ChatTurnRow(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    idx: idx ?? this.idx,
    role: role ?? this.role,
    body: body ?? this.body,
    offsetMs: offsetMs ?? this.offsetMs,
    durationMs: durationMs ?? this.durationMs,
    regionsJson: regionsJson.present ? regionsJson.value : this.regionsJson,
    metricsJson: metricsJson.present ? metricsJson.value : this.metricsJson,
  );
  ChatTurnRow copyWithCompanion(ChatTurnsCompanion data) {
    return ChatTurnRow(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      idx: data.idx.present ? data.idx.value : this.idx,
      role: data.role.present ? data.role.value : this.role,
      body: data.body.present ? data.body.value : this.body,
      offsetMs: data.offsetMs.present ? data.offsetMs.value : this.offsetMs,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      regionsJson: data.regionsJson.present
          ? data.regionsJson.value
          : this.regionsJson,
      metricsJson: data.metricsJson.present
          ? data.metricsJson.value
          : this.metricsJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChatTurnRow(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('idx: $idx, ')
          ..write('role: $role, ')
          ..write('body: $body, ')
          ..write('offsetMs: $offsetMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('regionsJson: $regionsJson, ')
          ..write('metricsJson: $metricsJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sessionId,
    idx,
    role,
    body,
    offsetMs,
    durationMs,
    regionsJson,
    metricsJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChatTurnRow &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.idx == this.idx &&
          other.role == this.role &&
          other.body == this.body &&
          other.offsetMs == this.offsetMs &&
          other.durationMs == this.durationMs &&
          other.regionsJson == this.regionsJson &&
          other.metricsJson == this.metricsJson);
}

class ChatTurnsCompanion extends UpdateCompanion<ChatTurnRow> {
  final Value<int> id;
  final Value<int> sessionId;
  final Value<int> idx;
  final Value<ChatRole> role;
  final Value<String> body;
  final Value<int> offsetMs;
  final Value<int> durationMs;
  final Value<String?> regionsJson;
  final Value<String?> metricsJson;
  const ChatTurnsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.idx = const Value.absent(),
    this.role = const Value.absent(),
    this.body = const Value.absent(),
    this.offsetMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.regionsJson = const Value.absent(),
    this.metricsJson = const Value.absent(),
  });
  ChatTurnsCompanion.insert({
    this.id = const Value.absent(),
    required int sessionId,
    required int idx,
    required ChatRole role,
    required String body,
    required int offsetMs,
    required int durationMs,
    this.regionsJson = const Value.absent(),
    this.metricsJson = const Value.absent(),
  }) : sessionId = Value(sessionId),
       idx = Value(idx),
       role = Value(role),
       body = Value(body),
       offsetMs = Value(offsetMs),
       durationMs = Value(durationMs);
  static Insertable<ChatTurnRow> custom({
    Expression<int>? id,
    Expression<int>? sessionId,
    Expression<int>? idx,
    Expression<String>? role,
    Expression<String>? body,
    Expression<int>? offsetMs,
    Expression<int>? durationMs,
    Expression<String>? regionsJson,
    Expression<String>? metricsJson,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (idx != null) 'idx': idx,
      if (role != null) 'role': role,
      if (body != null) 'body': body,
      if (offsetMs != null) 'offset_ms': offsetMs,
      if (durationMs != null) 'duration_ms': durationMs,
      if (regionsJson != null) 'regions_json': regionsJson,
      if (metricsJson != null) 'metrics_json': metricsJson,
    });
  }

  ChatTurnsCompanion copyWith({
    Value<int>? id,
    Value<int>? sessionId,
    Value<int>? idx,
    Value<ChatRole>? role,
    Value<String>? body,
    Value<int>? offsetMs,
    Value<int>? durationMs,
    Value<String?>? regionsJson,
    Value<String?>? metricsJson,
  }) {
    return ChatTurnsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      idx: idx ?? this.idx,
      role: role ?? this.role,
      body: body ?? this.body,
      offsetMs: offsetMs ?? this.offsetMs,
      durationMs: durationMs ?? this.durationMs,
      regionsJson: regionsJson ?? this.regionsJson,
      metricsJson: metricsJson ?? this.metricsJson,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (idx.present) {
      map['idx'] = Variable<int>(idx.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(
        $ChatTurnsTable.$converterrole.toSql(role.value),
      );
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (offsetMs.present) {
      map['offset_ms'] = Variable<int>(offsetMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (regionsJson.present) {
      map['regions_json'] = Variable<String>(regionsJson.value);
    }
    if (metricsJson.present) {
      map['metrics_json'] = Variable<String>(metricsJson.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChatTurnsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('idx: $idx, ')
          ..write('role: $role, ')
          ..write('body: $body, ')
          ..write('offsetMs: $offsetMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('regionsJson: $regionsJson, ')
          ..write('metricsJson: $metricsJson')
          ..write(')'))
        .toString();
  }
}

abstract class _$ChatDatabase extends GeneratedDatabase {
  _$ChatDatabase(QueryExecutor e) : super(e);
  $ChatDatabaseManager get managers => $ChatDatabaseManager(this);
  late final $ChatSessionsTable chatSessions = $ChatSessionsTable(this);
  late final $ChatTurnsTable chatTurns = $ChatTurnsTable(this);
  late final Index chatSessionsStarted = Index(
    'chat_sessions_started',
    'CREATE INDEX chat_sessions_started ON chat_sessions (started_at)',
  );
  late final Index chatTurnsSession = Index(
    'chat_turns_session',
    'CREATE INDEX chat_turns_session ON chat_turns (session_id, idx)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    chatSessions,
    chatTurns,
    chatSessionsStarted,
    chatTurnsSession,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'chat_sessions',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('chat_turns', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ChatSessionsTableCreateCompanionBuilder =
    ChatSessionsCompanion Function({
      Value<int> id,
      required DateTime startedAt,
      required DateTime endedAt,
      Value<String?> topicId,
      required String topicTitle,
      required Persona persona,
      required ChatMode mode,
      Value<String?> llmModelId,
      required String asrModelId,
      required String metricsJson,
      Value<String?> flagsJson,
      required int analysisVersion,
    });
typedef $$ChatSessionsTableUpdateCompanionBuilder =
    ChatSessionsCompanion Function({
      Value<int> id,
      Value<DateTime> startedAt,
      Value<DateTime> endedAt,
      Value<String?> topicId,
      Value<String> topicTitle,
      Value<Persona> persona,
      Value<ChatMode> mode,
      Value<String?> llmModelId,
      Value<String> asrModelId,
      Value<String> metricsJson,
      Value<String?> flagsJson,
      Value<int> analysisVersion,
    });

final class $$ChatSessionsTableReferences
    extends BaseReferences<_$ChatDatabase, $ChatSessionsTable, ChatSessionRow> {
  $$ChatSessionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ChatTurnsTable, List<ChatTurnRow>>
  _chatTurnsRefsTable(_$ChatDatabase db) => MultiTypedResultKey.fromTable(
    db.chatTurns,
    aliasName: 'chat_sessions__id__chat_turns__session_id',
  );

  $$ChatTurnsTableProcessedTableManager get chatTurnsRefs {
    final manager = $$ChatTurnsTableTableManager(
      $_db,
      $_db.chatTurns,
    ).filter((f) => f.sessionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_chatTurnsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ChatSessionsTableFilterComposer
    extends Composer<_$ChatDatabase, $ChatSessionsTable> {
  $$ChatSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get startedAt =>
      $composableBuilder(
        column: $table.startedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, int> get endedAt =>
      $composableBuilder(
        column: $table.endedAt,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get topicId => $composableBuilder(
    column: $table.topicId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get topicTitle => $composableBuilder(
    column: $table.topicTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Persona, Persona, String> get persona =>
      $composableBuilder(
        column: $table.persona,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<ChatMode, ChatMode, String> get mode =>
      $composableBuilder(
        column: $table.mode,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get llmModelId => $composableBuilder(
    column: $table.llmModelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get asrModelId => $composableBuilder(
    column: $table.asrModelId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metricsJson => $composableBuilder(
    column: $table.metricsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get flagsJson => $composableBuilder(
    column: $table.flagsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get analysisVersion => $composableBuilder(
    column: $table.analysisVersion,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> chatTurnsRefs(
    Expression<bool> Function($$ChatTurnsTableFilterComposer f) f,
  ) {
    final $$ChatTurnsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chatTurns,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatTurnsTableFilterComposer(
            $db: $db,
            $table: $db.chatTurns,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChatSessionsTableOrderingComposer
    extends Composer<_$ChatDatabase, $ChatSessionsTable> {
  $$ChatSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get topicId => $composableBuilder(
    column: $table.topicId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get topicTitle => $composableBuilder(
    column: $table.topicTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get persona => $composableBuilder(
    column: $table.persona,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mode => $composableBuilder(
    column: $table.mode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get llmModelId => $composableBuilder(
    column: $table.llmModelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get asrModelId => $composableBuilder(
    column: $table.asrModelId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metricsJson => $composableBuilder(
    column: $table.metricsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get flagsJson => $composableBuilder(
    column: $table.flagsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get analysisVersion => $composableBuilder(
    column: $table.analysisVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChatSessionsTableAnnotationComposer
    extends Composer<_$ChatDatabase, $ChatSessionsTable> {
  $$ChatSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, int> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get topicId =>
      $composableBuilder(column: $table.topicId, builder: (column) => column);

  GeneratedColumn<String> get topicTitle => $composableBuilder(
    column: $table.topicTitle,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<Persona, String> get persona =>
      $composableBuilder(column: $table.persona, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ChatMode, String> get mode =>
      $composableBuilder(column: $table.mode, builder: (column) => column);

  GeneratedColumn<String> get llmModelId => $composableBuilder(
    column: $table.llmModelId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get asrModelId => $composableBuilder(
    column: $table.asrModelId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get metricsJson => $composableBuilder(
    column: $table.metricsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get flagsJson =>
      $composableBuilder(column: $table.flagsJson, builder: (column) => column);

  GeneratedColumn<int> get analysisVersion => $composableBuilder(
    column: $table.analysisVersion,
    builder: (column) => column,
  );

  Expression<T> chatTurnsRefs<T extends Object>(
    Expression<T> Function($$ChatTurnsTableAnnotationComposer a) f,
  ) {
    final $$ChatTurnsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.chatTurns,
      getReferencedColumn: (t) => t.sessionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatTurnsTableAnnotationComposer(
            $db: $db,
            $table: $db.chatTurns,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ChatSessionsTableTableManager
    extends
        RootTableManager<
          _$ChatDatabase,
          $ChatSessionsTable,
          ChatSessionRow,
          $$ChatSessionsTableFilterComposer,
          $$ChatSessionsTableOrderingComposer,
          $$ChatSessionsTableAnnotationComposer,
          $$ChatSessionsTableCreateCompanionBuilder,
          $$ChatSessionsTableUpdateCompanionBuilder,
          (ChatSessionRow, $$ChatSessionsTableReferences),
          ChatSessionRow,
          PrefetchHooks Function({bool chatTurnsRefs})
        > {
  $$ChatSessionsTableTableManager(_$ChatDatabase db, $ChatSessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChatSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChatSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChatSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime> endedAt = const Value.absent(),
                Value<String?> topicId = const Value.absent(),
                Value<String> topicTitle = const Value.absent(),
                Value<Persona> persona = const Value.absent(),
                Value<ChatMode> mode = const Value.absent(),
                Value<String?> llmModelId = const Value.absent(),
                Value<String> asrModelId = const Value.absent(),
                Value<String> metricsJson = const Value.absent(),
                Value<String?> flagsJson = const Value.absent(),
                Value<int> analysisVersion = const Value.absent(),
              }) => ChatSessionsCompanion(
                id: id,
                startedAt: startedAt,
                endedAt: endedAt,
                topicId: topicId,
                topicTitle: topicTitle,
                persona: persona,
                mode: mode,
                llmModelId: llmModelId,
                asrModelId: asrModelId,
                metricsJson: metricsJson,
                flagsJson: flagsJson,
                analysisVersion: analysisVersion,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required DateTime startedAt,
                required DateTime endedAt,
                Value<String?> topicId = const Value.absent(),
                required String topicTitle,
                required Persona persona,
                required ChatMode mode,
                Value<String?> llmModelId = const Value.absent(),
                required String asrModelId,
                required String metricsJson,
                Value<String?> flagsJson = const Value.absent(),
                required int analysisVersion,
              }) => ChatSessionsCompanion.insert(
                id: id,
                startedAt: startedAt,
                endedAt: endedAt,
                topicId: topicId,
                topicTitle: topicTitle,
                persona: persona,
                mode: mode,
                llmModelId: llmModelId,
                asrModelId: asrModelId,
                metricsJson: metricsJson,
                flagsJson: flagsJson,
                analysisVersion: analysisVersion,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChatSessionsTable, ChatSessionRow>(table),
                  $$ChatSessionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({chatTurnsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (chatTurnsRefs) db.chatTurns],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (chatTurnsRefs)
                    await $_getPrefetchedData<
                      ChatSessionRow,
                      $ChatSessionsTable,
                      ChatTurnRow
                    >(
                      currentTable: table,
                      referencedTable: $$ChatSessionsTableReferences
                          ._chatTurnsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ChatSessionsTableReferences(
                            db,
                            table,
                            p0,
                          ).chatTurnsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.sessionId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ChatSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$ChatDatabase,
      $ChatSessionsTable,
      ChatSessionRow,
      $$ChatSessionsTableFilterComposer,
      $$ChatSessionsTableOrderingComposer,
      $$ChatSessionsTableAnnotationComposer,
      $$ChatSessionsTableCreateCompanionBuilder,
      $$ChatSessionsTableUpdateCompanionBuilder,
      (ChatSessionRow, $$ChatSessionsTableReferences),
      ChatSessionRow,
      PrefetchHooks Function({bool chatTurnsRefs})
    >;
typedef $$ChatTurnsTableCreateCompanionBuilder = ChatTurnsCompanion Function({
  Value<int> id,
  required int sessionId,
  required int idx,
  required ChatRole role,
  required String body,
  required int offsetMs,
  required int durationMs,
  Value<String?> regionsJson,
  Value<String?> metricsJson,
});
typedef $$ChatTurnsTableUpdateCompanionBuilder = ChatTurnsCompanion Function({
  Value<int> id,
  Value<int> sessionId,
  Value<int> idx,
  Value<ChatRole> role,
  Value<String> body,
  Value<int> offsetMs,
  Value<int> durationMs,
  Value<String?> regionsJson,
  Value<String?> metricsJson,
});

final class $$ChatTurnsTableReferences
    extends BaseReferences<_$ChatDatabase, $ChatTurnsTable, ChatTurnRow> {
  $$ChatTurnsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ChatSessionsTable _sessionIdTable(_$ChatDatabase db) =>
      db.chatSessions.createAlias('chat_turns__session_id__chat_sessions__id');

  $$ChatSessionsTableProcessedTableManager get sessionId {
    final $_column = $_itemColumn<int>('session_id')!;

    final manager = $$ChatSessionsTableTableManager(
      $_db,
      $_db.chatSessions,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_sessionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ChatTurnsTableFilterComposer
    extends Composer<_$ChatDatabase, $ChatTurnsTable> {
  $$ChatTurnsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get idx => $composableBuilder(
    column: $table.idx,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ChatRole, ChatRole, String> get role =>
      $composableBuilder(
        column: $table.role,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get offsetMs => $composableBuilder(
    column: $table.offsetMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get regionsJson => $composableBuilder(
    column: $table.regionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metricsJson => $composableBuilder(
    column: $table.metricsJson,
    builder: (column) => ColumnFilters(column),
  );

  $$ChatSessionsTableFilterComposer get sessionId {
    final $$ChatSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.chatSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatSessionsTableFilterComposer(
            $db: $db,
            $table: $db.chatSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChatTurnsTableOrderingComposer
    extends Composer<_$ChatDatabase, $ChatTurnsTable> {
  $$ChatTurnsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get idx => $composableBuilder(
    column: $table.idx,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get offsetMs => $composableBuilder(
    column: $table.offsetMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get regionsJson => $composableBuilder(
    column: $table.regionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metricsJson => $composableBuilder(
    column: $table.metricsJson,
    builder: (column) => ColumnOrderings(column),
  );

  $$ChatSessionsTableOrderingComposer get sessionId {
    final $$ChatSessionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.chatSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatSessionsTableOrderingComposer(
            $db: $db,
            $table: $db.chatSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChatTurnsTableAnnotationComposer
    extends Composer<_$ChatDatabase, $ChatTurnsTable> {
  $$ChatTurnsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get idx =>
      $composableBuilder(column: $table.idx, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ChatRole, String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get offsetMs =>
      $composableBuilder(column: $table.offsetMs, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get regionsJson => $composableBuilder(
    column: $table.regionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get metricsJson => $composableBuilder(
    column: $table.metricsJson,
    builder: (column) => column,
  );

  $$ChatSessionsTableAnnotationComposer get sessionId {
    final $$ChatSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.sessionId,
      referencedTable: $db.chatSessions,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ChatSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.chatSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ChatTurnsTableTableManager
    extends
        RootTableManager<
          _$ChatDatabase,
          $ChatTurnsTable,
          ChatTurnRow,
          $$ChatTurnsTableFilterComposer,
          $$ChatTurnsTableOrderingComposer,
          $$ChatTurnsTableAnnotationComposer,
          $$ChatTurnsTableCreateCompanionBuilder,
          $$ChatTurnsTableUpdateCompanionBuilder,
          (ChatTurnRow, $$ChatTurnsTableReferences),
          ChatTurnRow,
          PrefetchHooks Function({bool sessionId})
        > {
  $$ChatTurnsTableTableManager(_$ChatDatabase db, $ChatTurnsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChatTurnsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChatTurnsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChatTurnsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<int> idx = const Value.absent(),
                Value<ChatRole> role = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int> offsetMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<String?> regionsJson = const Value.absent(),
                Value<String?> metricsJson = const Value.absent(),
              }) => ChatTurnsCompanion(
                id: id,
                sessionId: sessionId,
                idx: idx,
                role: role,
                body: body,
                offsetMs: offsetMs,
                durationMs: durationMs,
                regionsJson: regionsJson,
                metricsJson: metricsJson,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int sessionId,
                required int idx,
                required ChatRole role,
                required String body,
                required int offsetMs,
                required int durationMs,
                Value<String?> regionsJson = const Value.absent(),
                Value<String?> metricsJson = const Value.absent(),
              }) => ChatTurnsCompanion.insert(
                id: id,
                sessionId: sessionId,
                idx: idx,
                role: role,
                body: body,
                offsetMs: offsetMs,
                durationMs: durationMs,
                regionsJson: regionsJson,
                metricsJson: metricsJson,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ChatTurnsTable, ChatTurnRow>(table),
                  $$ChatTurnsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({sessionId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (sessionId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.sessionId,
                        referencedTable: $$ChatTurnsTableReferences
                            ._sessionIdTable(db),
                        referencedColumn: $$ChatTurnsTableReferences
                            ._sessionIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ChatTurnsTableProcessedTableManager =
    ProcessedTableManager<
      _$ChatDatabase,
      $ChatTurnsTable,
      ChatTurnRow,
      $$ChatTurnsTableFilterComposer,
      $$ChatTurnsTableOrderingComposer,
      $$ChatTurnsTableAnnotationComposer,
      $$ChatTurnsTableCreateCompanionBuilder,
      $$ChatTurnsTableUpdateCompanionBuilder,
      (ChatTurnRow, $$ChatTurnsTableReferences),
      ChatTurnRow,
      PrefetchHooks Function({bool sessionId})
    >;

class $ChatDatabaseManager {
  final _$ChatDatabase _db;
  $ChatDatabaseManager(this._db);
  $$ChatSessionsTableTableManager get chatSessions =>
      $$ChatSessionsTableTableManager(_db, _db.chatSessions);
  $$ChatTurnsTableTableManager get chatTurns =>
      $$ChatTurnsTableTableManager(_db, _db.chatTurns);
}
