# Onyx plan

Spec: [Onyx.md](Onyx.md). Rules for working on the code: [CLAUDE.md](CLAUDE.md).

`[ ]` to do, `[~]` in progress, `[x]` done and checked on the tablet. Every finished task is committed and pushed.

## Decisions

| Date | Decision |
|---|---|
| 2026-12-13 | New app from scratch. The old build was deleted, and none of its code is reused. |
| 2026-12-13 | Flutter, Android first. Phone and tablet layouts from the start. |
| 2026-12-13 | Thai and English from the start. |
| 2026-12-13 | Offline first. Online features wait for phase 7. |
| 2026-12-13 | True black background. Glass comes from light and edges. Real blur only on the nav bar or one sheet, and off on weak devices. |
| 2026-12-13 | Bank slips arrive through the share sheet, and the user confirms each one. No folder watching, no reading notifications. |
| 2026-12-13 | Dock order: Home, History, +, Wallets, Settings. Tap + for the entry page, hold it for the wheel. |
| 2026-12-13 | Every place has browser-style top tabs and sub-tabs. New features become tabs, not new places. |
| 2026-12-13 | Pages are built from cards. The home page is a list of cards, so it can be re-ordered later. |

## Phase 0: Foundation

- [x] P0-1 Check tools: tablet, root, adb, agy, gh, Flutter
- [x] P0-2 Wipe the old repo, add spec and plan
- [x] P0-3 New Flutter project with strict lints
- [x] P0-4 Theme: colours, type, spacing, motion, light/full effects switch
- [x] P0-5 Onyx surface: light, edge, optional blur
- [x] P0-6 Thai and English text
- [x] P0-7 App frame: bottom bar on phone, side rail on tablet
- [x] P0-8 One command to build, install and screenshot on the tablet

## Phase 1: Daily core

Goal: use Onyx every day for real, without needing another app.

- [x] P1-1 Money type: whole satang, never floating point
- [x] P1-2 Database: wallets, categories, transactions, with tested upgrades
- [x] P1-3 First start goes straight to adding an entry, with a ready-made cash wallet
- [x] P1-4 Add expense, income, transfer with Onyx's own keypad (5 taps or fewer on phone)
- [x] P1-5 Tablet: keypad always open beside the history
- [x] P1-6 Wallets: cash, bank, e-wallet, savings, credit card, other
- [x] P1-7 Categories: ready-made set, editable
- [x] P1-8 History: by day, edit, delete with undo
- [x] P1-9 Home: total, spent today, spent this month, wallets, latest entries
- [x] P1-12 Dock with centre +, wheel, top tabs and sub-tabs, cards
- [x] P1-10 Backup to a file and restore, CSV export
- [~] P1-11 Speed check. Tablet: cold start 0.56 s, 10,000 entries scroll at 2 ms a frame. Phone (Redmi Note 14, 120 Hz, so 8.3 ms a frame): cold start 1.0 to 1.2 s
  - Glass on: Home 10 ms, History 8 to 9 ms. Glass off: Home 3 ms (slowest tenth 10 ms), History 2.5 ms. The dock's blur costs about 7 ms
  - [ ] Decide after the owner's phone test: cheaper glass, or glass off on slower phones
  - [ ] Tapping the words beside the effects switch should turn it too

## Phase 2: Daily comfort

- [ ] P2-1 Search and filters
- [ ] P2-2 Fix a wallet's balance when it doesn't match reality
- [ ] P2-3 Budgets
- [ ] P2-4 Recurring entries and bills, with reminders
- [ ] P2-5 Quick notes and shopping list; turn a ticked item into an expense
- [ ] P2-6 App lock and hide amounts
- [ ] P2-7 Home screen widget for adding an entry
- [ ] P2-8 Monthly summary and charts

## Phase 3: Slip import

- [ ] P3-1 Collect real slips (K PLUS, TrueMoney, NEXT) and write down what each contains
- [ ] P3-2 Receive images from the share sheet and the photo picker
- [ ] P3-3 Read the slip QR: bank and reference number
- [ ] P3-4 Read amount and date offline
- [ ] P3-5 Confirm screen, filled in
- [ ] P3-6 Warn about duplicates

## Phase 4: Credit and debt

- [ ] P4-1 Credit card: limit, statement date, due date
- [ ] P4-2 Installments: 0%, flat and reducing rate; extra principal payments
- [ ] P4-3 Loans: personal, vehicle, student; remaining principal and payoff progress
- [ ] P4-4 People: lent, borrowed, partial paybacks
- [ ] P4-5 Split bills
- [ ] P4-6 True net worth

## Phase 5: Goals and tax

- [ ] P5-1 Saving goals and wishlist with progress
- [ ] P5-2 Tax: tag income and deductions through the year, yearly summary and export

## Phase 6: Make it yours

- [ ] P6-1 Re-order and hide home sections
- [ ] P6-2 Themes
- [ ] P6-3 Illustrations

## Phase 7: Online

- [ ] P7-1 Cloud sync
- [ ] P7-2 AI assistant with voice
- [ ] P7-3 Camera receipt scan
