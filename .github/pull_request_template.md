## What changed

Closes #<issue>

## Reasoning

<!-- What was wrong, and how this change fixes it. -->

## Goals and non-goals

<!-- The scope of this PR, and what it deliberately leaves out. -->

## Verification

- [ ] `flutter gen-l10n` run if any ARB file changed
- [ ] `dart format lib/ test/` run
- [ ] `flutter analyze` prints `No issues found!`
- [ ] `flutter test --coverage --exclude-tags golden` passes
- [ ] `dart run tool/dcl_ratchet.dart` passes if a metric changed
- [ ] Tests added or updated for the behavior, including failure paths
- [ ] New strings added to the ARB files (no hardcoded English)
- [ ] Accessibility checked: labels, 48dp targets, text scaling, reduce motion
- [ ] No new network, analytics or account dependency
- [ ] User data is preserved (migration plus fixture test if a model changed)
- [ ] No `// ignore:` added to silence a lint

<!-- Paste the commands and their output. State if a device build was not possible. -->

## Notes

<!-- Tradeoffs, follow-ups, blockers. -->
