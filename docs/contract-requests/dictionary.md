# Contract requests: dictionary

Nothing was changed in `lib/core/contracts/` or `lib/core/models/`. Two suggestions:

1. `AppRoutes.dictionary = '/dictionary'` (today `dictionaryPath` in
   `lib/ui/dictionary/dictionary_routes.dart`, the same way `coachPath` works).
2. `ProgressBackup` could carry the word-of-the-day settings (on/off, time, words
   per day), so export and import keep them. Today they live in
   `dictionary_store.json` and are not backed up.
