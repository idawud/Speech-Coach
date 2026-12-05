import 'package:flutter/material.dart';

import '../shell/state_views.dart';
import 'chat_routes.dart';

/// Where Start leads until the conversation is built (task T8): it says so, records
/// nothing and saves nothing.
class ChatSessionScreen extends StatelessWidget {
  /// Creates the placeholder for [args].
  const ChatSessionScreen({super.key, required this.args});

  /// What was chosen on the chat home.
  final ChatSessionArgs args;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(args.topicTitle)),
    body: MessageView(
      icon: Icons.construction,
      title: "Conversations aren't built yet",
      message:
          'Nothing is being recorded or saved. The conversation itself arrives '
          'in a later version.',
      actionLabel: 'Back',
      onAction: () => Navigator.of(context).maybePop(),
    ),
  );
}
