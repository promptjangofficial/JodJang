# Onyx

Income and expense tracking for Android phones and tablets. Flutter, offline first, Thai and English. [Onyx.md](Onyx.md) is the owner's spec; [PLAN.md](PLAN.md) holds decisions and progress.

## Working on it

- `tool/check` must pass before every commit: text generation, formatting, analysis, colour rule, tests.
- `tool/tablet run [preview]` builds, installs and starts the app on the tablet. `preview` fills it with sample data. `tool/tablet phone` shrinks the display to phone size; always finish with `tool/tablet restore`.
- Look at UI changes on the tablet in landscape, portrait and phone size before calling them done.
- When a plan task is finished: tick it in PLAN.md, commit, push to `main`.
- `agy` with a Gemini 4 Neon model is available for research, review and separate small tasks, e.g. `agy --model gemini-4-neon-high --mode plan -p "..."`. Check its output before using it.

## Rules

- Money is `Money`, whole satang. Never a `double`.
- Colours come from `context.colors` (`lib/theme/tokens.dart`), distances from `Space`, durations from `Motion`.
- Every visible word is in both `lib/l10n/app_en.arb` and `app_th.arb`.
- Real blur only through `Glass`, at most one on screen, never inside a scrolling list. Everything must look finished with effects off.
- Nothing slow before the first frame.
- An amount may shrink to fit but is never cut off.
- No network use before phase 7.

