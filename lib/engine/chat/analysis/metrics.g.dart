// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'metrics.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_TurnMetrics _$TurnMetricsFromJson(Map<String, dynamic> json) => _TurnMetrics(
  words: (json['words'] as num).toInt(),
  speakingMs: (json['speakingMs'] as num).toInt(),
  spanMs: (json['spanMs'] as num).toInt(),
  openingLatencyMs: (json['openingLatencyMs'] as num).toInt(),
  pauses: (json['pauses'] as List<dynamic>)
      .map((e) => (e as num).toInt())
      .toList(),
  vocalFillers: (json['vocalFillers'] as num).toInt(),
  lexicalFillers: (json['lexicalFillers'] as num).toInt(),
  hedges: (json['hedges'] as num).toInt(),
  repetitions: (json['repetitions'] as num).toInt(),
  regionWordCounts: (json['regionWordCounts'] as List<dynamic>)
      .map((e) => (e as num).toInt())
      .toList(),
  pointFirst: json['pointFirst'] as bool?,
  usedExample: json['usedExample'] as bool,
);

Map<String, dynamic> _$TurnMetricsToJson(_TurnMetrics instance) =>
    <String, dynamic>{
      'words': instance.words,
      'speakingMs': instance.speakingMs,
      'spanMs': instance.spanMs,
      'openingLatencyMs': instance.openingLatencyMs,
      'pauses': instance.pauses,
      'vocalFillers': instance.vocalFillers,
      'lexicalFillers': instance.lexicalFillers,
      'hedges': instance.hedges,
      'repetitions': instance.repetitions,
      'regionWordCounts': instance.regionWordCounts,
      'pointFirst': instance.pointFirst,
      'usedExample': instance.usedExample,
    };

_SessionMetrics _$SessionMetricsFromJson(Map<String, dynamic> json) =>
    _SessionMetrics(
      turns: (json['turns'] as num).toInt(),
      words: (json['words'] as num).toInt(),
      speakingMs: (json['speakingMs'] as num).toInt(),
      wpm: (json['wpm'] as num).toDouble(),
      pausesPerMin: (json['pausesPerMin'] as num).toDouble(),
      longPausesPerMin: (json['longPausesPerMin'] as num).toDouble(),
      fillersPer100: (json['fillersPer100'] as num).toDouble(),
      hedgesPer100: (json['hedgesPer100'] as num).toDouble(),
      repetitionsPer100: (json['repetitionsPer100'] as num).toDouble(),
      meanAnswerSec: (json['meanAnswerSec'] as num).toDouble(),
      maxRegionWords: (json['maxRegionWords'] as num).toInt(),
      leadWithPointRate: (json['leadWithPointRate'] as num).toDouble(),
      exampleRate: (json['exampleRate'] as num).toDouble(),
      mattr: (json['mattr'] as num).toDouble(),
      intensifiersPer100: (json['intensifiersPer100'] as num).toDouble(),
      talkShare: (json['talkShare'] as num).toDouble(),
    );

Map<String, dynamic> _$SessionMetricsToJson(_SessionMetrics instance) =>
    <String, dynamic>{
      'turns': instance.turns,
      'words': instance.words,
      'speakingMs': instance.speakingMs,
      'wpm': instance.wpm,
      'pausesPerMin': instance.pausesPerMin,
      'longPausesPerMin': instance.longPausesPerMin,
      'fillersPer100': instance.fillersPer100,
      'hedgesPer100': instance.hedgesPer100,
      'repetitionsPer100': instance.repetitionsPer100,
      'meanAnswerSec': instance.meanAnswerSec,
      'maxRegionWords': instance.maxRegionWords,
      'leadWithPointRate': instance.leadWithPointRate,
      'exampleRate': instance.exampleRate,
      'mattr': instance.mattr,
      'intensifiersPer100': instance.intensifiersPer100,
      'talkShare': instance.talkShare,
    };

_FluencyFlags _$FluencyFlagsFromJson(Map<String, dynamic> json) =>
    _FluencyFlags(
      syllables: (json['syllables'] as num).toInt(),
      soundRepetitionsPer100Syll: (json['soundRepetitionsPer100Syll'] as num?)
          ?.toDouble(),
      acousticFillers: (json['acousticFillers'] as num?)?.toInt(),
      shown: json['shown'] as bool,
    );

Map<String, dynamic> _$FluencyFlagsToJson(_FluencyFlags instance) =>
    <String, dynamic>{
      'syllables': instance.syllables,
      'soundRepetitionsPer100Syll': instance.soundRepetitionsPer100Syll,
      'acousticFillers': instance.acousticFillers,
      'shown': instance.shown,
    };

_Priority _$PriorityFromJson(Map<String, dynamic> json) => _Priority(
  metric: $enumDecode(_$MetricIdEnumMap, json['metric']),
  band: $enumDecode(_$BandEnumMap, json['band']),
  value: (json['value'] as num).toDouble(),
  tipId: json['tipId'] as String,
);

Map<String, dynamic> _$PriorityToJson(_Priority instance) => <String, dynamic>{
  'metric': _$MetricIdEnumMap[instance.metric]!,
  'band': _$BandEnumMap[instance.band]!,
  'value': instance.value,
  'tipId': instance.tipId,
};

const _$MetricIdEnumMap = {
  MetricId.fillers: 'fillers',
  MetricId.leadWithPoint: 'leadWithPoint',
  MetricId.hedges: 'hedges',
  MetricId.pace: 'pace',
  MetricId.longPauses: 'longPauses',
  MetricId.answerLength: 'answerLength',
  MetricId.repetitions: 'repetitions',
  MetricId.intensifiers: 'intensifiers',
};

const _$BandEnumMap = {
  Band.good: 'good',
  Band.ok: 'ok',
  Band.workOnIt: 'workOnIt',
};
