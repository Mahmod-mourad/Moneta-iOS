# ADR 031: What may leave the app into widgets

Date: 2026-12-24. Status: accepted.

## Context

A widget is on the Home Screen or the Lock Screen, where the app's lock does not protect it, and it runs in a process of its own that reads
files shared with the app. Anyone who picks up the phone can look at it.

## Decision

- **Totals only.** The app writes one small file: the total of all accounts, the spending of this month, and for each budget its category,
  limit and what is spent. No account, name, shop, transaction or token goes there.
- **The widget has no session and asks nobody.** It reads the file. So it can be old, and says so after a day. The spending and the budgets
  disappear when their month is over. Both are worked out ahead, as entries of the timeline, so that they come true without the app.
- **"Hide balances" and the app lock leave the numbers out of the file.** The widget then has nothing to cover. That happens at
  once when either is turned on, and again at the start of the app, in case it was killed in between. A lock setting that cannot be
  read counts as on.
- **The Lock Screen widget shows a percentage, never an amount.** The widgets for the Home Screen do show amounts. iOS can also show those beside
  the Lock Screen (Today View) and in StandBy. The app asks iOS not to suggest them there, and marks all numbers as private, so that iOS covers
  them on a locked phone, but only when the person has turned off that access in Settings. "Hide balances" is the sure way.
- **It is removed at log out, when the app learns that the session has ended, when it starts with nobody signed in, and when somebody else signs
  in.** After the session has ended, nothing is written until somebody signs in.
- **The file has no complete protection, but "until first unlock".** iOS asks for new entries while the phone is locked too. It is not in backups.
- **Widgets are reloaded when something they show is different**, at most once an hour for a new date alone, and at every start with balances hidden, in case the last
  reload was missed. The file is written when the
  app is left, after a sync in the foreground and after a background refresh. It is not written from saved rows while the bank cannot be
  reached: old numbers would get the date of today.
- **The "Seen" button** in the budgets widget writes a second file, so that the app and the widget never write the same one. A warning comes
  back at a higher level or in the next month.

- **A sum with another currency in it says so.** There is room for one number, so the total and the spending of the month are converted to euros
  with the demo rates, as on Home. The widget puts "≈" in front, and Siri says that other currencies were converted. A budget has no such
  mark, although other currencies are converted for it too: in the app the Budgets screen explains it, and a widget has no room. A report keeps the
  currencies apart (ADR 029), so its euro figure can be smaller.

## Rejected

- **Hiding the numbers only in the view.** They would still be in a file that a second process reads, and one forgotten view would show them.
- **Sharing the app's stores with the widget.** It would be always as fresh as the app, but the whole history would leave the app's folder.
- **A session in the widget.** Tokens would have to be in a shared Keychain, for a number that may be some hours old.
- **Showing numbers with the app lock on.** Somebody who locks the app does not expect its balance beside the clock.

## Consequences

- When balances are shown again without a connection, the widget stays empty until the bank answers.
- "Hide balances" also covers every amount in the app: Home, the transaction list and its details, and the form of a transfer. A budget keeps
  its percentage. Reports and Ask Moneta are replaced by a sentence, because they are about nothing else. Amounts stay in the review and the result
  of a transfer, where nobody may approve what they cannot see, in fields that the person fills in, and in files that they export.
- A payment is in the widget only after the app ran.
- The month ends at midnight in the time zone where the numbers were saved. After a flight the widget can drop them some hours early or late, until
  the app runs again.
- On a phone the App Group needs signing with a team. Only the simulator was tried.
