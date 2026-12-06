/// The speech-pattern card of the summary, and the help page it points to.
///
/// Wording rules (docs/chat-plan.md, "Speech patterns"): never say or imply that the
/// user has a stammer, a stutter, a disorder or a diagnosis; only the plan's
/// sentences; links only to the approved addresses, opened only when tapped.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/chat/chat_content.dart';
import '../../../data/chat/chat_content_repository.dart';
import '../../../data/chat/chat_settings.dart';
import '../chat_routes.dart';
import '../chat_settings_section.dart';
import '../summary/chat_summary_screen.dart' show chatLinkOpenerProvider;

/// The resources the card and the help page link to: NHS, STAMMA, ASLTIP, RCSLT.
const List<String> speechPatternResourceIds = [
  'nhs-stammering',
  'stamma-get-help',
  'asltip-find',
  'rcslt-therapy',
];

/// The help page's extra link, for speech that has become slurred or unclear.
const String unclearSpeechResourceId = 'nhs-dysarthria';

/// What the card says; [per100] is the rate rounded to a whole number.
String speechPatternCardText(int per100) =>
    'We noticed some repeated sounds (about $per100 per 100 syllables). This '
    "app can't diagnose anything and often mis-hears. If you've noticed this "
    'yourself and it bothers you, a speech and language therapist can help.';

/// Said on the help page; the emergency line must stay.
const String speechPatternEmergencyText =
    'If your speech changes suddenly, call 999.';

/// A link that opens in the browser, only when tapped.
class ResourceLinkButton extends ConsumerWidget {
  /// Creates a button for [resource], which must have a web address.
  const ResourceLinkButton({super.key, required this.resource});

  /// The page to open.
  final ChatResource resource;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = resource.url;
    if (url == null) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () async {
          final messenger = ScaffoldMessenger.of(context);
          var opened = false;
          try {
            opened = await ref.read(chatLinkOpenerProvider)(url);
          } on Exception catch (e) {
            debugPrint('Chat: could not open a link ($e).');
          }
          if (!opened) {
            messenger.showSnackBar(
              SnackBar(content: Text("Couldn't open the link: $url")),
            );
          }
        },
        icon: const Icon(Icons.open_in_new),
        label: Text(resource.title),
      ),
    );
  }
}

/// The resources named by [ids], in that order, from [content].
List<ChatResource> resourcesById(ChatContent content, List<String> ids) => [
  for (final id in ids) ...content.resources.where((r) => r.id == id),
];

/// The note shown in a summary when the same sounds were repeated in enough
/// conversations. Only built when detection is on, the switch is on and the saved
/// findings say to show it.
class SpeechPatternCard extends ConsumerWidget {
  /// Creates the card for a rate of [per100] repeated sounds per 100 syllables.
  const SpeechPatternCard({super.key, required this.per100});

  /// The rate, rounded.
  final int per100;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final content = ref.watch(chatContentProvider).value;
    return Card(
      key: const Key('speech-pattern-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const ExcludeSemantics(child: Icon(Icons.graphic_eq)),
                const SizedBox(width: 8),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'A note about repeated sounds',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(speechPatternCardText(per100)),
            if (content != null)
              for (final resource in resourcesById(
                content,
                speechPatternResourceIds,
              ))
                ResourceLinkButton(resource: resource),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => context.push(chatSpeechHelpPath),
                  child: const Text('About these notes'),
                ),
                TextButton(
                  onPressed: () => saveChatSettings(
                    context,
                    ref,
                    (s) => s.copyWith(fluencyNotes: false),
                  ),
                  child: const Text('Turn these notes off'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// What these notes are, what they cannot tell, and where to find help.
class SpeechHelpScreen extends ConsumerWidget {
  /// Creates the screen.
  const SpeechHelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final content = ref.watch(chatContentProvider);
    Widget header(String text) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(text, style: theme.textTheme.titleMedium),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('About speech-pattern notes')),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                header('What this is'),
                const Text(
                  'After a conversation, the app can listen again to your '
                  'answers, on your phone, for sounds that were repeated '
                  'several times in a row. If that keeps happening over '
                  'several conversations, the summary shows a short note. '
                  'The recording is deleted straight afterwards, and nothing '
                  'leaves your phone.',
                ),
                header("What it can't do"),
                const Text(
                  "It can't diagnose anything, and it often mis-hears. It "
                  "can't hear silent stops, stretched sounds, tension, "
                  'avoiding words, voice problems, slurred speech or '
                  'very fast, run-together speech. It leaves swapped sounds '
                  'alone, because they cannot be told apart from an accent.',
                ),
                header('When a note is shown'),
                const Text(
                  'Only when a conversation has at least 300 syllables, '
                  'about 3 or more repeated sounds per 100 syllables were '
                  'heard, and at least 2 of your last 3 conversations of '
                  'that length did the same. The figure of 3 is a rough '
                  "reference that hasn't been checked for this app. It is "
                  'not a medical measure.',
                ),
                header('Filler sounds'),
                const Text(
                  'The app also listens for sounds like "um" and "er" that '
                  'the transcript missed, and adds them to your filler '
                  'count.',
                ),
                header('Turning it off'),
                const Text(
                  'You can turn these notes off at any time in Settings, '
                  'under Chat.',
                ),
                header('Help and information'),
                const Text(
                  'If you have noticed this yourself and it bothers you, a '
                  'speech and language therapist can help. These are '
                  'places to start.',
                ),
                switch (content) {
                  AsyncData(:final value) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final resource in resourcesById(value, [
                        ...speechPatternResourceIds,
                        unclearSpeechResourceId,
                      ]))
                        ResourceLinkButton(resource: resource),
                    ],
                  ),
                  AsyncError() => const Text(
                    "The links couldn't be loaded.",
                    key: Key('speech-help-no-links'),
                  ),
                  _ => const Padding(
                    padding: EdgeInsets.all(8),
                    child: LinearProgressIndicator(),
                  ),
                },
                header('In an emergency'),
                Text(
                  speechPatternEmergencyText,
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row for Settings that opens the help page.
class SpeechHelpTile extends StatelessWidget {
  /// Creates the row.
  const SpeechHelpTile({super.key});

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.info_outline),
    title: const Text('About speech-pattern notes'),
    onTap: () => context.push(chatSpeechHelpPath),
  );
}

/// Whether the notes may be shown: detection is validated and the user's switch is
/// on.
bool speechNotesOn({required bool validated, required ChatSettings settings}) =>
    validated && settings.fluencyNotes;
