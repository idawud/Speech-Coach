import 'package:flutter/material.dart';

import '../../../engine/chat/device/device_events.dart';

/// The words of a pause, in one place so every reason is covered the same way.
class PauseWording {
  /// Creates the wording.
  const PauseWording({
    required this.icon,
    required this.title,
    required this.message,
    required this.action,
  });

  /// The words for [reason]; [canResume] is false while the cause still lasts.
  factory PauseWording.of(PauseReason reason, {required bool canResume}) {
    const kept =
        'The microphone is off and an unfinished answer was not kept. '
        'The question will be asked again.';
    return switch (reason) {
      PauseReason.appHidden => const PauseWording(
        icon: Icons.pause_circle_outline,
        title: 'Paused',
        message:
            'An unfinished answer was not kept. The question will be asked '
            'again.',
        action: 'Resume',
      ),
      PauseReason.otherAppAudio => const PauseWording(
        icon: Icons.volume_off_outlined,
        title: 'Paused: another app is using the sound',
        message: '$kept Tap Resume when the other app has finished.',
        action: 'Resume',
      ),
      PauseReason.phoneCall => PauseWording(
        icon: Icons.phone_in_talk_outlined,
        title: canResume ? 'The call has ended' : 'Paused for a call',
        message: canResume
            ? 'Nothing was recorded during the call. Tap Resume to carry on: '
                  'the last question will be asked again.'
            : 'Nothing is recorded during a call. When it has ended, come back '
                  'and tap Resume.',
        action: 'Resume',
      ),
      PauseReason.headsetRemoved => const PauseWording(
        icon: Icons.headset_off_outlined,
        title: 'Paused: headphones disconnected',
        message:
            '$kept It carries on through the phone, so check the volume first.',
        action: 'Resume',
      ),
      PauseReason.deviceChanged => const PauseWording(
        icon: Icons.headset_mic_outlined,
        title: 'Paused: audio device changed',
        message:
            '$kept It carries on with the headset or speaker that is '
            'connected now.',
        action: 'Resume',
      ),
    };
  }

  /// Leading icon.
  final IconData icon;

  /// Headline.
  final String title;

  /// Explanation.
  final String message;

  /// Button label.
  final String action;
}

/// What the screen shows while a conversation is paused. Resume is disabled, and
/// says why, while a call is on.
class PauseCard extends StatelessWidget {
  /// Creates the card.
  const PauseCard({
    super.key,
    required this.reason,
    required this.canResume,
    required this.onResume,
  });

  /// Why the conversation is paused.
  final PauseReason reason;

  /// Whether Resume can be tapped.
  final bool canResume;

  /// Called when the user taps Resume.
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final words = PauseWording.of(reason, canResume: canResume);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: Icon(
                words.icon,
                size: 48,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            // Read out when it appears, so a screen-reader user knows why the
            // conversation stopped.
            Semantics(
              liveRegion: true,
              container: true,
              child: Column(
                children: [
                  Text(
                    words.title,
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    words.message,
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: canResume ? onResume : null,
              child: Text(words.action),
            ),
          ],
        ),
      ),
    );
  }
}
