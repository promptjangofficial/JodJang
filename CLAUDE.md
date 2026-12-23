# JodJang

Income and expense tracking for Android phones and tablets, and a showcase for PromptJang. Flutter, offline first, Thai and English. It was called Onyx at first. [PLAN.md](PLAN.md) holds features, decisions and progress.

## Working on it

- `tool/check` must pass before every commit: text generation, formatting, analysis, colour rule, tests.
- `tool/tablet run [preview]` builds, installs and starts the app on the tablet. `preview` fills it with sample data, `first` shows the very first start. `tool/tablet phone` shrinks the display to phone size; always finish with `tool/tablet restore`.
- `tool/key` makes, copies and checks the signing key. It lives in `~/.keys/jodjang`, outside the repo; never read, print or move it. Release builds stop without it, profile builds fall back to the debug key. An app signed with another key refuses to update: never uninstall it to get past that without a checked backup and the owner's yes.
- `tool/release` builds the APK for everyone from the last commit and puts it on GitHub, only when the owner asks. Raise both parts of the version in `pubspec.yaml` first. The file is always `JodJang.apk`, because the README links to it.
- After a change to the tables: raise `schemaVersion`, run `tool/schema`, write the step in `onUpgrade`. Put new tables in the backup too, and keep old backups readable.
- Look at UI changes on the tablet in landscape, portrait and phone size before calling them done.
- When a plan task is finished: tick it in PLAN.md, commit, push to `main`. The repo belongs to the GitHub account `promptjangofficial`; this clone is set up for it, so leave the global git and `gh` settings alone.
- `agy` with a Gemini 4 Neon model is available for research, review and separate small tasks, e.g. `agy --model gemini-4-neon-high --mode plan -p "..."`. Check its output before using it.

## Rules

- Money is `Money`, whole satang. Never a `double`.
- Colours come from `context.colors` (`lib/theme/tokens.dart`), distances from `Space`, durations from `Motion`. Drawings use `Dye`.
- Every visible word is in both `lib/l10n/app_en.arb` and `app_th.arb`.
- The design follows promptjang.com: flat fills, no gradients, shadows or blur. Mitr for headings and amounts, Prompt for the rest.
- Everything tappable is a `Press`: `pop` for actions, `marks` for going somewhere, `wave` for choices.
- Pictures are drawn in `lib/art/pictures.dart`, not image files. `flutter test tool/art/sheet_test.dart` and `tool/art/parrot_test.dart` draw them all to `build/shots/`. `tool/art/pages_test.dart` draws the main pages with sample data to `build/shots/pages/`, in every look. It does not replace a look on the device.
- The parrot shows what already happened. It never delays anything, and never comments on spending as good or bad.
- Everything works and looks finished with animation off. A resting screen draws no frames.
- Nothing slow before the first frame.
- An amount may shrink to fit but is never cut off.
- No network use before phase 7.

Notes about the owner's own devices and folders are in `CLAUDE.local.md`, which is not in the repo.
