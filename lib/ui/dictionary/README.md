# lib/ui/dictionary

The Dictionary tab (`/dictionary`, between Coach and Settings).

- `dictionary_screen.dart`: search with suggestions, the day's words, recent words.
  `?day=YYYY-MM-DD` shows another day (the notification payload).
- `word_entry_screen.dart` (`/dictionary/word/:word`): IPA from Britfone through
  `ContentRepository.lookup`, play and play slowly, definitions and examples.
- `word_of_day/`: the scheduler (28 one-shot notifications, topped up at each
  launch) and the settings section shown on the Settings screen. Ids 2000-2999 are
  reserved, one per date. The plug-in's `cancel(id)` also removes a shown
  notification, so only pending ids are cancelled.
- `word_of_day/word_of_day_controller.dart`: the only way to change what is booked
  or saved (start-up restore, settings changes, "Delete all data"), one at a time.
- Data: `lib/data/dictionary/`, built by `tools/content/dictionary/`.
- Notification set-up shared with the daily reminder:
  `lib/ui/settings/local_notifications_init.dart`. Never call the plug-in's
  `initialize` elsewhere (it would replace the tap callback) or its `cancelAll`.

Tests: `test/ui/dictionary/`, `test/data/dictionary/`,
`test/ui/goldens/dictionary_golden_test.dart`.
