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
- **"Hide balances" and the app lock leave the numbers out of the file.** The widget then has nothing to cover. A lock setting that cannot be
  read counts as on.
- **On the Lock Screen there is a percentage, never an amount.** All numbers are also marked as private, so that iOS covers them on a locked
  phone when the person has set that.
- **It is removed at log out, when the session ends, and when somebody else signs in.**
- **The file has no complete protection, but "until first unlock".** iOS asks for new entries while the phone is locked too. It is not in backups.
- **Widgets are reloaded only when something they show is different.** The file is written when the app is left, after a sync in the foreground and
  after a background refresh.
- **The "Seen" button** in the budgets widget writes a second file, so that the app and the widget never write the same one. A warning comes
  back at a higher level or in the next month.

## Rejected

- **Hiding the numbers only in the view.** They would still be in a file that a second process reads, and one forgotten view would show them.
- **Sharing the app's stores with the widget.** It would be always as fresh as the app, but the whole history would leave the app's folder.
- **A session in the widget.** Tokens would have to be in a shared Keychain, for a number that may be some hours old.
- **Showing numbers with the app lock on.** Somebody who locks the app does not expect its balance beside the clock.

## Consequences

- "Hide balances" also covers the balances on Home in the app. Lists, budgets and reports still show amounts, because one has to open them.
- A payment is in the widget only after the app ran.
- On a phone the App Group needs signing with a team. Only the simulator was tried.
