# Changelog

## Unreleased

- Home: the total first, then "New transfer", the accounts, this month's figures and the newest transactions. A tap on an account shows its
  transactions. The name is one line, and the rest of the profile is in Settings.
- Red is only for danger now. Payments are not red any more, and a budget that is close to its limit is amber, also in the widgets.
- Widgets: the total balance and the budgets on the Home Screen, what is left of a budget on the Lock Screen.
- "Hide balances" in Settings covers the amounts in the app and leaves the numbers out of widgets and Siri. The app lock does the last part too.
- Receipts: scan one or choose a photo. The shop, total, currency and date are read on the phone (English, Arabic, German) and offered
  for checking, and so is the transaction that fits. The picture stays on the phone; what the receipt says is synced.
- The question before logging out now says what is deleted from the phone.
- Shortcuts for Siri and Spotlight: the balance, this month's spending, and a note on the newest transaction.
- Reports: a week, month, quarter or year with income, spending by category, day by day and by shop, next to the period before. Each can be
  shared as a PDF (English, Arabic, German) and as a CSV table.
- Budgets: a monthly limit per category, a notification when it gets close or is reached, quiet hours, and links to a budget. They
  sync, and are part of the export.
- Notes, tags and your own category on a transaction, also without a connection. They sync when it is back, and the app asks when a
  note was changed in two places. An accepted category is no longer kept on one phone only, and can be changed back.
- The export has your notes and tags, and search finds them in the rows saved on the phone.
- German, next to English and Arabic, also for the questions Ask Moneta reads. Not checked by a native speaker yet.
- Privacy screen: what is stored and sent, export of the profile, accounts, transactions, budgets and receipt details as PDF and JSON, and deleting the account.
- Fixed: a transfer without an answer was forgotten when the app was closed, and sending it again made a second one. It is saved before it
  is sent now, and the app asks the bank about it at the next start.
- Fixed: when a balance had changed, a transfer showed the new price only after Home, the list and the budgets had loaded again.
- Fixed: an open sheet could be read in the app switcher, and sheets were laid out left to right in Arabic.
- Fixed: at the largest text sizes amounts broke in the middle and the chosen account was cut off in a transfer.
- Fixed: VoiceOver did not say that a filter was on in Transactions.
- Fixed: at those sizes a long shop name or recipient was cut off while typing. The field grows now.
- Fixed: a saved list that could not be read was reported as a complete total of zero.
- Stronger borders and secondary text with Increase Contrast, and no transfer animation with Reduce Motion.
- Ask Moneta: spending questions in English, Arabic and German, answered on the device by fixed rules. Apple's on-device
  model can name a category for some everyday English words. It never produces a figure.
- Category suggestions that change nothing until accepted, and last month's figures.
- A switch in Settings that turns the on-device model off, and a time limit on every request to it.
- Event counts without any text or amount, MetricKit summaries and two feature flags. Nothing leaves the phone.
- Faster: questions and filters over a long history (5,000 rows: 3.7 s to 0.7 s for a question, on the simulator).
- Fixed after a full review: a deletion or log out that was interrupted is finished later, a request of one person is never sent again
  in the session of the next, a new account counts in budgets and reports at once, and a budget changed during a sync keeps the change.
- Fixed: receipt totals with a hidden minus, tax added on top or an unknown currency are no longer called clear.
- Fixed: "How much was I paid" is about income, and Ask Moneta knows shops from earlier months.
- Fixed: the values on the transaction details screen were too light to read comfortably (under 4.5:1).
- Fixed: the app waited for the server at every start, so without a connection the saved accounts, transactions and unsent edits could
  not be reached. It now opens with them and asks the server afterwards.
- Fixed: whoever installed the app again on the same phone was signed in as the last person. The first start of an install now removes
  what an earlier one left in the Keychain.
- Fixed: when a transfer had no answer, "Check status" could say that nothing was sent although the bank might still have the first
  request, and the next confirmation was a new transfer. It now stays open until the bank gives an answer that settles it.
- Fixed: "New transfer" did nothing while the last transfer was still pending.
- Fixed: a name, amount or IBAN copied from an Arabic message was refused because of marks that nobody can see.
- Fixed: the amounts in the transaction filter were read with the separator of the app's language and not with the one that the
  keyboard types, so "12,50" could become 1250.
- Fixed: an amount changed while the price was loading was dropped, and a message about the accounts stayed after they had loaded.
- Fixed: a slow answer could save an older balance over a newer one, for the next start, the widgets and Siri.
- Fixed: Ask Moneta understood Egyptian Arabic only. It now reads Standard Arabic and the most common Gulf words, and in English
  "What's ..." and "How much did I get paid". "دفعت كام عملية" is answered with a number of payments and not with their sum.
- Fixed: a receipt total above "+ VAT" and the total of an Arabic credit note were called clear.
- Fixed: in Arabic a dollar amount was drawn with the sign in front of its letters, as "$US".

## 1.0.0 (2026-12-23)

The first release is a source release on GitHub. There is no installable build, no TestFlight and no
App Store listing, because the project has no paid Apple Developer membership. See
[docs/release.md](docs/release.md). All data is mock.

### Features
- Sign in against a mock bank, silent token refresh, Keychain storage, app lock with Face ID or passcode.
- Accounts with a total in EUR (fixed demo rates).
- Transactions: cached, paged, searchable and filterable, with a UIKit list for large histories.
- Transfers between currencies with a server-side price, Face ID bound to the amount and recipient, and safe
  handling of a lost connection (idempotency key, lookup before retry).
- English and Arabic (right to left), light and dark.

### Quality
- 564 package tests, 28 app unit tests, UI tests for the full journey in English and Arabic, and 28 component
  snapshots. 101 tests in the mock API (not published).
- Fastlane lanes (`test`, `ui`, `packages`, `documentation`, `build`). GitHub Actions workflows for the app (this
  repository) and for the mock API (its own local repository, not published), both written. The app workflow runs lint, size, architecture and secret checks on GitHub. Its build and test
  job was started there and stopped before it built anything, and the mock API workflow has never run.
- `MonetaNetworking` has a DocC catalog and a runnable example.
- App icon, launch color, privacy manifest, version bound to one build setting.

### Known gaps
See "Known limitations" in the README of that version. The main ones: nothing run on a real device, VoiceOver not run, CI does not
build or test, no TestFlight.
