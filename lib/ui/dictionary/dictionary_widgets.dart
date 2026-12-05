import 'package:flutter/material.dart';

import '../coach/sounds/coach_speech.dart';

/// A play button for the utterance [id] that turns into stop while it speaks.
class SpeakButton extends StatelessWidget {
  /// Creates the button.
  const SpeakButton({
    super.key,
    required this.speech,
    required this.id,
    required this.text,
    required this.tooltip,
    this.rate = 1.0,
    this.icon = Icons.volume_up_outlined,
  });

  /// The screen's speech helper.
  final CoachSpeech speech;

  /// Key of this button in [CoachSpeech.playing].
  final String id;

  /// What to say.
  final String text;

  /// Label for the tooltip and screen readers.
  final String tooltip;

  /// Speaking rate.
  final double rate;

  /// Icon while idle.
  final IconData icon;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: speech.playing,
    builder: (context, playing, _) => IconButton(
      icon: Icon(playing == id ? Icons.stop : icon),
      tooltip: playing == id ? 'Stop' : tooltip,
      onPressed: () => speech.toggle(id, text, rate: rate),
    ),
  );
}
