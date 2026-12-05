# Handoff: Chat tab

Branch `feat/chat`. Plan: `docs/chat-plan.md`. Only Phase 1 (T1-T5) is built here.

## T1: navigation

- Tabs are now Home, Practise, Progress, Coach, Chat (4), Dictionary (5).
- Settings (with Licences under it) is a full-screen route, opened by the gear in
  Home's app bar and by the Dictionary's "daily notification" button (both push).
- Chat paths: `lib/ui/chat/chat_routes.dart`. `/chat` and `/chat/...` are gated
  until onboarding is done; `/chat-session` is not (like Read).
- Choice: "Delete all data" now goes to Home afterwards, which redirects to
  onboarding. Before, Settings was a tab, so the next tab tap did this; going back
  from a pushed Settings would not have.
- Edited outside the chat folders, as the plan lists or as its changes required:
  shell router, Home, Dictionary screen, Settings screen, their READMEs and tests,
  `integration_test/e2e/journey.dart` and
  `integration_test/W0-scaffold/app_smoke_test.dart` (both tapped a Settings tab).
- Home goldens (`home`, `home_empty`) need regenerating on Linux (new gear).

## T2: content

- `assets/content/chat/`: 48 topics (16 per category), 8 tips (one per measure that
  can be a priority), 14 resources (the 8 approved links, 6 technique cards). All
  text was written for this app. Not yet reviewed by a person.
- Parser `lib/data/chat/chat_content.dart` (with the six generic probes), loader and
  providers `chat_content_repository.dart`.
- Choices: one tip per measure (`pace` and `answerLength` cover both directions);
  resource `region` is `uk`, `global` or `any`; the "count your fillers on a replay"
  card says to use the phone's own recorder, because this app keeps no audio.
