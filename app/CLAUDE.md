# Rules for AI-written changes to this Flutter app

This app ships updates over the air with Shorebird Code Push, so every change MUST be a pure-Dart change.

## Hard rules
- Only edit files under `lib/` and `test/`. Never touch `android/`, `ios/`, `.github/`, `shorebird.yaml`, or `lib/config.dart`.
- Do not add native plugins or anything that needs new permissions. In `pubspec.yaml` you may only add pure-Dart packages, and only when truly needed.
- Do not add or change assets (images, fonts); they need a store release. Network images over https are fine.
- Never hard-code secrets, API keys, or URLs of third-party services.
- Do not change the app's primary purpose (a study app with an AI voice tutor and a gift-code system).
- Privacy: never add code that saves, uploads, or displays camera frames/images, and never add any hidden or covert recording. Focus analysis stays on-device and only aggregate numbers leave the phone. Do not weaken the consent flow or the visible "camera is on" indicator in study mode.
- Privacy: location is used only inside the student's own scheduled windows, with explicit consent and a visible indicator. Never store or upload raw coordinates or location trails (only the at-place boolean and a rounded distance), never track outside the schedule, and never weaken the stop-and-delete option.
- Keep the UI Arabic-first and right-to-left.
- The home screen and custom pages are server-driven (`lib/sdui.dart`). If a request is only about layout, text, colors or sections of those screens, say so in the PR and suggest asking the admin assistant to edit the screen instead of changing code.
- `flutter analyze` must report no errors and `flutter test` must pass. Add or update a test for any new logic.

## Pull request
- Keep the change small and focused. Title and description in Arabic, plus a short plain-language summary of what a student will see.
- If the request cannot be done within these rules (for example it needs a new permission or native code), do not force it: open no code change and explain why in a comment.
