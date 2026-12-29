# JodJang plan

Rules for working on the code: [CLAUDE.md](CLAUDE.md).

`[ ]` to do, `[~]` in progress, `[x]` done and checked on the devices. Every finished task is committed and pushed.

## Decisions

| Date | Decision |
|---|---|
| 2026-12-13 | New app from scratch. The old build was deleted, and none of its code is reused. |
| 2026-12-13 | Flutter, Android first. Phone and tablet layouts from the start. |
| 2026-12-13 | Thai and English from the start. |
| 2026-12-13 | Offline first. Online features wait for phase 7. |
| 2026-12-13 | ~~True black, glass, light and edges.~~ Replaced by the next three lines: it looked good but had no soul, and the blur cost 7 ms a frame on the phone. |
| 2026-12-13 | The app is now called JodJang (จดจัง). It is a showcase for PromptJang: an offline app with everything a finance tracker should have. The repo moved to `promptjangofficial/JodJang`. |
| 2026-12-13 | Design like promptjang.com: flat shapes, navy and coral, Mitr and Prompt, light and dark, no gradients, shadows or blur. More illustration than the site: every category and wallet type has its own drawing. |
| 2026-12-13 | The parrot from the site lives in the app and shows what happens to the money: wallets are jars on a shelf, and it carries the coin when something is saved. It never makes anyone wait and never scolds. |
| 2026-12-13 | Bank slips arrive through the share sheet, and the user confirms each one. No folder watching, no reading notifications. |
| 2026-12-13 | Dock order: Home, History, +, Wallets, Settings. Tap + for the entry page, hold it for the wheel. |
| 2026-12-13 | Every place has browser-style top tabs and sub-tabs. New features become tabs, not new places. |
| 2026-12-13 | Pages are built from cards. The home page is a list of cards, so it can be re-ordered later. |
| 2026-12-13 | The source is public to read, but all rights are reserved. It can be opened up later; an open license could not be taken back. |
| 2026-12-13 | One public app for offline and online, not two builds. Online features stay off until the user signs in, and offline stays complete. The server is private, in its own repo, and holds the AI prompts, billing and every API key. |
| 2026-12-13 | Fixing a balance adds a correction that can be seen and undone. It never counts as spending or income. |
| 2026-12-13 | A budget is for a calendar month, for one category or for all spending. Nothing carries over. Going over is shown as a number, in the same colours as staying under. |
| 2026-12-13 | What comes back never adds an entry by itself. It waits on the home page until the user confirms, changes or skips it. Reminders come at 9:00, may be a few minutes late, and are our own small piece of Android code instead of a package. |
| 2026-12-13 | Notes and shopping are one list. Everything ticked is saved as one expense for the whole trip, with the known prices added up and the total open to change. |
| 2026-12-13 | Deleting a wallet never loses an entry or money. An empty one is deleted right away. One with entries or money is hidden, or everything in it moves to another wallet and the total stays the same. The last wallet in use stays. All of it can be undone. |
| 2026-12-14 | The same for a category: its entries move to another one or to none. Its budget is deleted with it, because two limits cannot be added up for the user. |
| 2026-12-14 | The app lock is the device's own screen lock, so there is no extra PIN to forget. It closes at the start and after a minute away. On a device without a screen lock it opens, because nobody should be shut out of their own data. Reminders leave out amounts while the lock is on or amounts are hidden. |
| 2026-12-14 | Hidden amounts are dots of one length everywhere. Bars, jars and percentages stay, and so does an amount the user opens to edit. |
| 2026-12-15 | The widget only opens the form and never shows an amount, because anyone can see a home screen. A half-typed entry is kept when it is tapped. There are two sizes to pick from, because Xiaomi's home screen cannot resize widgets. |
| 2026-12-15 | A month that is still running is compared with the same days of the month before, because a month that has just begun would always look cheap. More and less are said in the same colours. |
| 2026-12-15 | The rules for debts are in [docs/thai-debt-rules.md](docs/thai-debt-rules.md), with what was read at the source and what was only reported. They change often: look again before each task of phase 4. |
| 2026-12-15 | A card bill is what was owed at the end of its statement day, less what was moved onto the card since. A refund is not a payment. The least to pay is an estimate, and the app says so. |
| 2026-12-15 | Instalments are spending when they are paid: the down payment on the day, then each piece once the user confirms it on Home. What is still owed stays in the plan, outside the wallets, so card bills and balances need no change and P4-6 can add it up. Whole price on day one was turned down: a 0% card plan would land on one bill, and one month's spending would hold a year of pieces. |
| 2026-12-15 | Pieces keep their numbers and days. Paying extra or everything gives new terms from the next piece. Only 0% and reducing-rate plans take part payments: a flat rate does not get cheaper for them. Paying everything off early is an estimate with the hire purchase rebate, which the user corrects with what the lender asks. |
| 2026-12-15 | Rates are whole millionths a year, so no money is worked out with floating point. A flat rate's pieces are split into interest and price by the effective rate, as the Bank of Thailand asks. |
| 2026-12-15 | Loans live beside instalments, in a Debts tab of Wallets. Only their interest is spending. Borrowed money comes in, and the principal goes back out, as loan money: neither income nor spending, like a correction. A confirmed piece is two entries, principal and interest. A new loan says which wallet the money went into, or that it went into none, such as straight to a seller or before the app. |
| 2026-12-15 | A student loan follows the fund's yearly table at 1%, due on 5 July, with no interest in the first year. Paying extra makes the rest of the table smaller, never shorter. Monthly plans of the fund are entered as a reducing rate. |
| 2026-12-15 | Money with people lives in a People sub-tab of Debts. Lending, borrowing and paying back are loan money between a wallet and a person, neither income nor spending, so parts paid back simply add up. What they owe is what was owed before the app plus what moved since. There is no interest rate and no due date: what is paid back beyond what was owed is saved as interest, income or spending. Thai law allows at most 15% a year between people, so a rate was left out rather than checked. |
| 2026-12-15 | A split bill is not a record of its own: it is written down as the entries People already has. When the user paid, their share is spending and every other share is lent to that person. When someone else paid, the user's share is spending and borrowed from them, in and out of a wallet that is not a card, so no balance moves. What the others owe the payer is not the user's. Equal shares give the satang that do not divide to the payer. It starts from the entry form, the People tab or a person's page. |
| 2026-12-19 | Net worth is everything the user has less everything they owe, in a tab of Wallets and on Home once there is more to it than the wallets. Debts count without the interest still to come. Hidden wallets count too, on a line of their own. A home or car loan would make it look far too low by itself, so things the user owns (a house, a vehicle, gold) can be added with a value they set themselves. These are not wallets and never change the total on Home, and each shows the day its value is from. |
| 2026-12-19 | Goals and wishes are one thing: an amount to reach, with progress. A wish can also be bought, which writes one expense and finishes it. What is saved is either set aside by hand, which is only a note and changes no balance, or everything in one wallet kept for it. A wallet counts for one open goal only, so no money is counted twice. How much of the wallets is not set aside is always shown, as a number and not as advice. |
| 2026-12-19 | Tax shows totals and limits, and estimates no tax: income by type, what was withheld, and what was paid for each deduction next to the most that counts, to copy into the Revenue Department's return. An estimate would need questions about the family and would look more certain than it is. A category can count as a type of income or a deduction, and one entry can say otherwise. What was taken off pay before it arrived is added by hand and counts as earned. The rules and their sources are in [docs/thai-tax-rules.md](docs/thai-tax-rules.md) and have to be looked up again each year (`taxRulesYear`). |
| 2026-12-19 | The owner wants the tax worked out after all, so it is, from the income down in the order of the ภ.ง.ด.90 form, with every step shown: that is what makes it possible to check. The user only says what no entry can tell: family, age, which share of expenses, tax paid half-yearly. Until then it is for one person without family, and says so. Dividends stay out as finally taxed, because their tax credit depends on each company; interest goes in if the user wants. It gives no advice on paying less. |
| 2026-12-20 | Slips are read on the phone with zxing-cpp and Tesseract, which need no permission and no network. They were tried on 132 real slips first: every amount was right and every date fitted the time the slip was saved, while the QR never has the amount. It makes the app about 13 MB larger. What could not be read is left empty for the user, never guessed. |
| 2026-12-20 | Any entry can have pictures, and an imported slip is always attached to its entry. They are files in the app's own storage, kept as WebP of at most 1280 pixels on the short side and without the place and other details a photo carries, and go into the backup, which becomes a zip. They stay when the original is deleted from the phone. |
| 2026-12-21 | The first start asks three short things before the app opens: language, wallets with what is in them, and theme and app lock. Before, it went straight to the first entry. All have an answer already, and nothing is written before the end. An account and online use become steps of it in phase 7. |
| 2026-12-21 | Versions are released on GitHub as one APK for all ARM devices, always called `JodJang.apk`, so the link in the README gets the newest one. Betas are not marked as pre-releases, because GitHub's link to the latest version leaves those out. Google Play and the App Store come later. |
| 2026-12-23 | The jars stay on Home, where the parrot brings the coins, and leave the Wallets place: there every wallet looked the same. They carry the icon of the bank or app. |
| 2026-12-23 | The icons of banks and apps are drawn in our own flat shapes with the brand's colour, like every other picture, no image files. They stay the trademarks of their owners, which the licenses page says. The rules of Google Play are looked up before S-5. |
| 2026-12-23 | New ready-made categories: only the common ones are shown, the others start hidden, so the entry form stays short. Merit and insurance count for no tax by themselves: donations only count through e-Donation, and insurance is of several kinds. |
| 2026-12-30 | A new entry shows a clock until a time is chosen, as it is simply made now. The time is always written from 00:00 to 23:59, as on slips. |
| 2026-12-30 | The app makes a backup by itself when the user leaves it, or while it is open when one is a day late. No background service: nothing changes while the app is closed. Each installation has an id in its file names and only ever removes its own, so devices can share a folder. |
| 2026-12-30 | A search looks into slip references only from six characters on. Shorter numbers are in many of them by chance and would hide the amounts. |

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
- [x] P1-11 Speed check, see the redesign for the current numbers

## Redesign: JodJang

- [x] R-1 New name, app id and repo. Backups made by Onyx can still be restored
- [x] R-2 Colours for light and dark, type, motion, the three answers to a touch
- [x] R-3 Drawings for categories and wallet types, all in code, no image files
- [x] R-4 The parrot: sits, looks, sleeps, talks, flies; can be picked up and put anywhere
- [x] R-5 Home as a scene that follows the hour, with a jar for every wallet
- [x] R-6 All pages, forms, dock, rail and wheel in the new style
- [x] R-7 Theme and animation settings
- [x] R-8 App icon and start screen
- [x] R-9 Show JodJang on promptjang.com: [its page](https://promptjang.com/th/products/jodjang/)

Phone (Redmi Note 14, 8.3 ms a frame at 120 Hz), 10,000 entries: scrolling 2.5 to 3 ms, slowest tenth 3 to 5 ms. Changing pages 5.5 ms, slowest tenth 7 to 8 ms, a few up to 12 ms. Cold start about 1.2 s. With glass, scrolling took 8 to 10 ms. Search results scroll at 3 ms, slowest tenth 4 to 5 ms. The summary scrolls at 2.7 ms and changes months at 4.5 ms, slowest tenth 6 to 8 ms. Net worth, goals, tax and the tax calculator scroll at 2.2 to 3 ms, slowest tenth 2.5 to 4 ms; changing between them 2 to 4.5 ms, slowest tenth 3 to 5.5 ms. Arranging the home page: dragging 3.3 ms with one frame of 16 to 20 ms when a card is dropped, switching a card 5 to 6 ms, slowest tenth 8.4 ms, at most 12 ms. After the polish: the wallets scroll at 2.4 ms, slowest tenth 3 to 4 ms; the categories at 2.6 to 4 ms, slowest tenth 4.5 to 6 ms; changing between the two 3 ms, slowest tenth 4 to 5 ms. Arranging the categories: scrolling and dragging 4 ms, slowest tenth 5 ms, at most 12.5 ms.

## Before sharing the app

- [x] S-1 License, and a page in Settings with the licenses of fonts and packages
- [x] S-2 A release signing key of its own, made and checked with `tool/key`. Phone and tablet run the app signed with it
- [x] S-3 Setup at the first start: language, wallets, theme and lock. Checked on the tablet in all three sizes and on the phone
- [x] S-4 First beta, 0.1.0, on GitHub with `tool/release`, and a download table in the README
  - [x] 0.1.1 with the polish, released on 2026-12-23 with the text in [docs/release-0.1.1.md](docs/release-0.1.1.md). Releases are built on the PC: in the Tablet workspace the NDK's linker crashes under box64
  - [x] 0.1.2 with the time of entries, more from slips and automatic backup, released on 2026-12-30 with the text in [docs/release-0.1.2.md](docs/release-0.1.2.md)
- [ ] S-5 Google Play
- [ ] S-6 App Store, which needs an iOS version first

## Phase 2: Daily comfort

- [x] P2-1 Search and filters: a tab in History that looks in notes, categories, wallets and amounts, by date, wallet and category
- [x] P2-2 Fix a wallet's balance when it doesn't match reality
- [x] P2-3 Budgets: a monthly limit for a category or for all spending, as a tab and a card in Home
- [x] P2-4 Recurring entries and bills, with reminders: a tab in Home, and a card with what is due
- [x] P2-5 Quick notes and shopping list: a tab and a card in Home, what is ticked becomes one expense
- [x] P2-6 App lock and hide amounts: tried by the owner with a fingerprint on the phone and a screen lock on the tablet
- [x] P2-7 Home screen widget for adding an entry: three buttons, or one small one. Can be placed from Settings
- [x] P2-8 Monthly summary and charts: a tab in Home with income and spending of 6 or 12 months, categories next to the month before, and the biggest expenses

## Easier to control

Asked for by the owner: most things are still hard to edit or manage.

- [x] Q-1 Hold a wallet: the wheel opens with edit, rename, fix balance, hide and delete
- [x] Q-2 Hold an entry in History: select several, then delete them at once, with undo
- [x] Q-3 Filter the lists in History by wallet and category, not only in Search
- [x] Q-4 The same hold for categories, budgets, recurring entries and the list

## Phase 3: Slip import

Started on 2026-12-20 with real slips from BAAC Mobile, Krungthai NEXT, K PLUS, TrueMoney, True App and PaoTang. What is in them, and how well they can be read, is in [docs/slip-formats.md](docs/slip-formats.md).

- [x] P3-1 Collect real slips and write down what each contains
- [x] P3-2 Pictures on any entry: added from the photo picker, seen large, taken off with undo
- [x] P3-3 Pictures in the backup: the file becomes a zip, and the old ones can still be restored
- [x] P3-4 Receive slips, one or several, from the share sheet and the photo picker; they wait behind the app lock
- [x] P3-5 Read the slip QR: bank, reference, checksum, and say so when it is no slip
- [x] P3-6 Read amount, fee and date offline, and fill them in. On PaoTang, which has no QR, the amount is what was paid after the share of the government, and price, share and paid must fit together
- [x] P3-7 Confirm screen: the entry form filled in with the slip attached, one after another when there are several. It remembers which wallet each kind of slip was paid from
- [x] P3-8 Warn about duplicates: the same picture, the same reference, a True App bill that is also in TrueMoney, or the same amount at the same time

## Phase 4: Credit and debt

- [x] P4-1 Credit card: limit, statement day and due day; the open bill on Home and on the card's page, paid with one transfer, with a reminder
- [x] P4-2 Installments: 0%, flat and reducing rate; extra principal payments; a down payment. A tab in Wallets, pieces wait on Home. Pieces paid before an extra payment or a pay-off stay in the list
- [x] P4-3 Loans: personal, vehicle, student, home; remaining principal and payoff progress. A sub-tab of Debts in Wallets, pieces wait on Home
- [x] P4-4 People: lent, borrowed, partial paybacks. A People sub-tab of Debts, with what was owed before the app
- [x] P4-5 Split bills: equally or by amount, paid by the user or by someone else. From the entry form, the People tab or a person's page
- [x] P4-6 True net worth: a tab in Wallets and a card in Home, with what it is made of and things the user owns. Checked on the tablet in all three sizes, and for speed on the phone

## Phase 5: Goals and tax

- [x] P5-1 Saving goals and wishlist with progress: a Goals tab in Wallets and a card in Home. Set aside by hand or kept in a wallet, with what a month takes to be there in time; a wish is bought as one expense. Checked on the tablet in all three sizes, and for speed on the phone
- [x] P5-2 Tax: a Tax tab in Home with this year and last, income and deductions by category or marked on an entry, amounts added by hand, and a CSV file. Limits for tax year 2569. Checked on the tablet in all three sizes, and for speed on the phone
- [x] P5-3 Tax calculator: what is still to pay or comes back, with income, expenses, allowances, donations and each step of the rates, and the 0.5% way. Checked against the Revenue Department's own example, on the tablet in all three sizes, and for speed on the phone

## Phase 6: Make it yours

- [x] P6-1 Arrange the home page: cards are dragged into another order or switched off, from the end of Home or from Settings, with a way back to the first order. The total with the jars stays on top but can be switched off. Checked on the tablet in all three sizes, and for speed on the phone
- [x] P6-2 Themes: light and dark came with the redesign
- [x] P6-3 Illustrations: came with the redesign

## Polish

Asked for by the owner on 2026-12-23: a better look, above all on the wallet page, real bank and app icons, and more category icons and ready-made categories. It comes before S-5, so the store pictures show the new look.

What is weak now, seen at phone size with sample data:

- Wallets: every wallet is the same jar, so three banks look alike. A card is about 150 high with little in it, and only four fit on a phone. Home already has the jars.
- One wallet: the jar takes the best place and says nothing the balance does not. There is no in and out of the month, and no quick way to move money.
- New wallet: all banks have the same picture, in one long line that hides most of them.
- Categories: icons stand bare here but on a round patch in History. White parts nearly vanish on light patches (receipt, pill, house). A few do not say what they mean, such as the bars for interest.

- [x] U-1 Pages as pictures: a tool that draws the main pages with sample data, light and dark, phone and tablet, Thai and English, in seconds and without a device. `sheet_test.dart` makes its folder `build/shots/` itself
- [x] U-2 Marks: a drawn icon with the brand's colour for BAAC, Krungthai, KBank, SCB, Bangkok Bank, Krungsri, GSB, ttb, GHB, LINE BK, TrueMoney, PaoTang, ShopeePay and KTC. Each is checked against the official one, and readable at 24 as well as 64. Brand colours live in `lib/theme/tokens.dart`. Checked on the phone, and on the tablet in all three sizes
- [x] U-3 A wallet knows its brand: a new column (schema 19) and backup field, old backups still readable. Wallets whose name is exactly a ready-made one get theirs by themselves. The brand can be changed or taken off, and without one the picture of the type is shown. Used wherever a wallet is shown, also on the jars of Home. Checked on the phone, and on the tablet in all three sizes
- [x] U-4 Wallets tab: the total on top, then low rows grouped by type with icon, name and balance, at least seven on a phone. A credit card shows how much of its limit is used. Two columns on the tablet. Checked on the phone, and on the tablet in all three sizes
- [x] U-5 Page of one wallet: icon, name and balance on top, what came in and went out this month, and buttons for add, transfer and fix balance. The card bill stays. Checked on the phone, and on the tablet in all three sizes
- [x] U-6 New wallet: first a grid of banks and apps by icon, then name and amount. The same grid in the first setup. Checked on the phone, and on the tablet in all three sizes
- [x] U-7 Category icons: redraw the weak ones, the same round patch everywhere, and white parts that stay visible in both themes. Keys never change. Checked on the phone, and on the tablet in all three sizes
- [x] U-8 About 40 more icons, offered in groups: food, travel, home, health, fun, family, money, work. Such as delivery, dessert, bus, parking, water, internet, clothes, dentist, insurance, temple, lottery, wedding. Checked on the phone, and on the tablet in all three sizes
- [x] U-9 More ready-made categories. Expense: delivery, snacks, taxi, vehicle care, rent, water and internet, household things, clothes, medicine, insurance, sport, children, merit and donations, social events, lottery. Income: money from family, overtime, dividends, rent, state support, cashback. Added after the ones already there, also for people who have the app. One whose name is already used is skipped, and one the user deleted never comes back. What each counts as for tax is checked against [docs/thai-tax-rules.md](docs/thai-tax-rules.md). Five expenses and two incomes are shown, the rest start hidden. Checked on the phone, and on the tablet in all three sizes
- [x] U-10 Categories can be dragged into another order, so the ones used most stay first in the entry form. The button beside Expense and Income opens the list, which also shows and hides them. Checked on the phone, and on the tablet in all three sizes
- [x] U-11 A look over every other page for spacing, sizes, cut-off tabs, contrast of cards and buttons, empty pages and long Thai words. The list of findings goes here first, then they are fixed one page at a time. Looked at as drawn pages in every look, filled and empty. Checked on the phone, and on the tablet in all three sizes
  - Spending and Summary: three large amounts touched each other. Now there is always a gap, and they shrink a little instead
  - Loans in Thai: the date of the next piece was cut off. It goes to a second line in one piece
  - Deleting a category: what happens to its budget was below a long list. Now it stays above the button
  - Empty pages all had the same receipt. Now most have a picture of their own
  - Found on the tablet: forms had no visible edge in the dark theme, names in Due were cut after a few letters, the card bill on Home had no icon of its bank, the parrot stood on the first letter of headings, and white icons on chips vanished in the light theme
  - Found by review, each with a test now: a backup from 0.1.0 made the cash wallet a KBank one, a new credit card became a bank account when it got the icon of a bank, a category of the user kept out a ready-made one of the other kind, and large text pushed the choices out when deleting

Order: U-1, then U-2 to U-6 for wallets, U-7 to U-10 for categories, U-11 last. Speed is measured on the phone again after U-4 and U-11.

## Easier to track

Asked for by the owner on 2026-12-30.

- [x] E-1 The time of an entry, such as 12:42: before the category and wallet in History, and a button beside the day in the form. A slip fills it in, and it stays when only the day is changed. Home says the day instead for entries that are not from today. Checked on the tablet in all three sizes; scrolling speed on the phone is still to be measured
- [x] E-2 What a slip says stays with its entry: an icon of its own in History, and the bank or app with the reference beside the picture when the entry is opened. Read from the picture, so it is there for older entries too. Checked on the tablet in all three sizes, with a made-up slip
- [x] E-3 Backup by itself: into a folder the user picks once, every day, week or month, keeping the last five. Settings says when the last one was made, and Home when one failed. Checked on the tablet in all three sizes, with real files
  - Found by review: a backup could start while a file to restore was being picked, one from the same day was removed before the new one was whole, and after setting the clock back the new one was the one removed
- [x] E-4 A new entry takes the category that the last entry with the same note had, until the user picks one. Checked on the tablet in all three sizes
- [x] E-5 The reference of a slip is copied with one tap, and the line itself says so for a moment. Checked on the tablet in all three sizes
- [x] E-6 Search finds the reference number of a slip or six characters of it, and a filter in the search and the history shows only entries with a slip. The QR codes of pictures attached by hand are read once in the background, those of older versions too. Checked on the tablet in all three sizes, also with a slip attached by hand
  - Found by review: a backup restored during the very first reading, and one picture that cannot be read kept out all others

## Phase 7: Online

- [ ] P7-1 Cloud sync
- [ ] P7-2 AI assistant with voice
- [ ] P7-3 Camera receipt scan
