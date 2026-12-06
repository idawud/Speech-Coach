/// Per-answer marks for repeated sounds and extra filler sounds, in the summary's
/// transcript.
///
/// Same careful wording as the card (docs/chat-plan.md, "Speech patterns"): it says
/// what was heard, that the app often mis-hears, and never says or implies a
/// stammer, a stutter, a disorder or a diagnosis. Each mark is an icon and words,
/// never colour alone, and has a spoken label.
library;

import 'package:flutter/material.dart';

import '../summary/session_record.dart' show decodeTurnPatterns;

/// "Repeated sounds heard: 2".
String repeatedSoundsText(int count) =>
    count == 1 ? 'Repeated sound heard: 1' : 'Repeated sounds heard: $count';

/// "Extra filler sounds heard: 1".
String extraFillersText(int count) => count == 1
    ? 'Extra filler sound heard: 1'
    : 'Extra filler sounds heard: $count';

/// One line under the transcript legend that says the marks can be wrong.
const String turnPatternMarksNote =
    'Sound notes below an answer can be wrong: this app often mis-hears and '
    "can't diagnose anything.";

/// Whether an answer with [metricsJson] gets any mark.
bool hasTurnMarks(String? metricsJson) {
  final found = decodeTurnPatterns(metricsJson);
  return found != null && (found.repeatedSounds > 0 || found.extraFillers > 0);
}

/// The marks of one answer, built from its saved figures. Nothing (an empty box)
/// when the answer has no pattern data or nothing was heard.
class TurnPatternMarks extends StatelessWidget {
  /// Creates the marks for an answer with [metricsJson] as saved.
  const TurnPatternMarks({super.key, required this.metricsJson});

  /// The answer's saved figures.
  final String? metricsJson;

  @override
  Widget build(BuildContext context) {
    final found = decodeTurnPatterns(metricsJson);
    if (found == null ||
        (found.repeatedSounds == 0 && found.extraFillers == 0)) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    Widget mark(IconData icon, String text) => Semantics(
      label: '$text. This can be wrong.',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(text, style: theme.textTheme.bodySmall),
        ],
      ),
    );
    return Padding(
      key: const Key('turn-pattern-marks'),
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        children: [
          if (found.repeatedSounds > 0)
            mark(Icons.graphic_eq, repeatedSoundsText(found.repeatedSounds)),
          if (found.extraFillers > 0)
            mark(Icons.more_horiz, extraFillersText(found.extraFillers)),
        ],
      ),
    );
  }
}
