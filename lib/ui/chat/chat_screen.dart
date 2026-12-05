import 'package:flutter/material.dart';

import '../shell/state_views.dart';

/// The Chat tab. A placeholder until the chat home is built.
class ChatScreen extends StatelessWidget {
  /// Creates the screen.
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chat')),
    body: const MessageView(
      icon: Icons.forum_outlined,
      title: 'Conversation practice is on its way',
      message: 'This tab is not ready to use yet.',
    ),
  );
}
