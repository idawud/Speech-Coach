// The Chat section of Settings.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_coach/data/chat/chat_settings.dart';
import 'package:speech_coach/data/coach/coach_store.dart';
import 'package:speech_coach/engine/chat/models/chat_model_store.dart';
import 'package:speech_coach/ui/chat/chat_settings_section.dart';
import 'package:speech_coach/ui/theme/app_theme.dart';

import 'chat_harness.dart';

class _ReadOnlyStore extends InMemoryCoachStore {
  @override
  Future<void> write(String key, Map<String, Object?> value) =>
      Future.error(Exception('disk full'));
}

void main() {
  Future<void> pump(WidgetTester tester, ChatFakes fakes) async {
    tallView(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: fakes.overrides,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(child: ChatSettingsSection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('shows both models with their sizes and the defaults', (
    tester,
  ) async {
    await pump(tester, ChatFakes());
    expect(find.text('On this phone (160 MB)'), findsOneWidget);
    expect(find.text('On this phone (1120 MB)'), findsOneWidget);
    expect(find.text('Delete'), findsNWidgets(2));
    expect(find.text('3 s'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('chat-fluency-notes')))
          .value,
      true,
    );
    // The AI opinion is off by default and says what it is.
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('chat-content-comment')))
          .value,
      false,
    );
    expect(find.textContaining('Off by default'), findsOneWidget);
    expect(find.textContaining('shown once and not saved'), findsOneWidget);
  });

  testWidgets('the AI opinion switch is saved on its own', (tester) async {
    final fakes = ChatFakes();
    await pump(tester, fakes);
    await tap(tester, find.byKey(const Key('chat-content-comment')));
    final saved = await ChatSettingsRepository(fakes.store).load();
    expect(saved.contentComment, isTrue);
    expect(saved.fluencyNotes, isTrue);
    await tap(tester, find.byKey(const Key('chat-content-comment')));
    expect(
      (await ChatSettingsRepository(fakes.store).load()).contentComment,
      isFalse,
    );
  });

  testWidgets('saves auto-finish, questions and the notes switch', (
    tester,
  ) async {
    final fakes = ChatFakes();
    await pump(tester, fakes);

    await tap(tester, find.byKey(const Key('chat-auto-finish')));
    for (final choice in ['Off', '2 s', '3 s', '4 s', '6 s']) {
      expect(find.text(choice), findsWidgets);
    }
    await tap(tester, find.text('Off').last);
    await tap(tester, find.byKey(const Key('chat-questions')));
    await tap(tester, find.text('8').last);
    await tap(tester, find.byKey(const Key('chat-fluency-notes')));

    expect(
      await ChatSettingsRepository(fakes.store).load(),
      const ChatSettings(autoFinishMs: 0, questions: 8, fluencyNotes: false),
    );
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
  });

  testWidgets('says when a setting cannot be saved', (tester) async {
    await pump(tester, ChatFakes()..store = _ReadOnlyStore());
    await tap(tester, find.byKey(const Key('chat-fluency-notes')));
    expect(
      find.text("The setting couldn't be saved. Please try again."),
      findsOneWidget,
    );
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(const Key('chat-fluency-notes')))
          .value,
      true,
    );
  });

  testWidgets('deletes a model only after confirming', (tester) async {
    final fakes = ChatFakes();
    await pump(tester, fakes);
    await tap(tester, find.text('Delete').first);
    await tap(tester, find.text('Keep'));
    expect(
      fakes.models.status(ChatModelKind.asr).state,
      ChatDownloadState.downloaded,
    );

    await tap(tester, find.text('Delete').first);
    fakes.speech.available = false;
    await tap(tester, find.widgetWithText(TextButton, 'Delete').last);
    expect(
      fakes.models.status(ChatModelKind.asr).state,
      ChatDownloadState.notDownloaded,
    );
    expect(find.text('Not downloaded'), findsOneWidget);
  });

  testWidgets('offers the downloads', (tester) async {
    final fakes = ChatFakes(downloaded: {});
    await pump(tester, fakes);
    expect(find.text('Not downloaded'), findsNWidgets(2));
    await tap(
      tester,
      find.widgetWithText(FilledButton, 'Download over Wi-Fi (1120 MB)'),
    );
    expect(fakes.models.downloads, [(ChatModelKind.llm, true)]);
    expect(find.textContaining('Downloading'), findsOneWidget);
  });
}
