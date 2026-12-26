# ADR 027: Budget alerts are worked out on the phone

Date: 2026-12-24. Status: accepted.

## Context

A person wants to know when a budget is nearly used up. Someone has to compare the transactions with the limits: the server or the
phone. There is no paid Apple Developer account, so no server can send a push to this app.

## Decision

- **The phone compares and tells.** `CheckAlertsUseCase` runs after every sync while the app is open (so also after a new category), after a
  budget or a setting changes, after a transfer, and in a background refresh. It uses the same `BudgetCalculator` as the screen, so a notification never says something
  else than the app.
- **Each alert is given once per budget, month and level.** The alerts that are true now are kept in a file in the person's folder
  and compared the next time. What stops being true, for example after a refund, is taken off the notification list and can come
  again. Reaching the limit replaces the earlier warning.
- **Nothing is said when transactions are missing.** An unread page, an account the app cannot read, or only saved rows because the bank
  cannot be reached: then no alert is given and none is taken back. The next point is about the ones nobody has seen yet.
- **"No budgets yet" is only said when the bank said so.** The store remembers whether the server's list was ever read. If it was not and the
  bank cannot be reached, the screen shows an error, and an export says that it is not complete.
- **The list of given alerts is saved before the notification is posted.** If the app is stopped in between, one alert is lost. The other
  order could give the same one on every launch.
- **A notification has the category and the percentage, never an amount**, because anyone can read a locked screen.
- **During quiet hours** an alert is scheduled for their end. Until then nobody has seen it, so it does not count as told. Every check
  starts with these alerts, before it reads a transaction: one that is switched off or whose budget was removed is taken back, and the
  others move to the end of the current quiet hours. So this works without a connection, and also when the app was closed right after
  the choice. The first version did it after reading, and only when it was told that the settings had changed. Two reviews found alerts
  that came although they were switched off. If the quiet hours are switched off, the alert keeps its time until the transactions show
  that it is still true. An alert that was switched off is told when it is switched on again and still true. An alert names
  its month, because one from the last evening of a month arrives in the next.
- **The end of a session takes every notification back**, with one call that needs no list and no signed-in person. A person can log out
  on the lock screen, where their features were never built. The first version removed only what the running session knew, and two
  reviews found that the alerts of one person could stay for the next. After signing in again, what is still true is told again. The
  exception is a session that had already ended when the app started: then the phone still remembers its alerts as given.
- **The last change to a budget wins** when two phones change it. It is one number that the person sees and can change back. An edit that
  is sent again after a lost answer is not applied twice (ADR 026).

## Rejected

- **The server compares and pushes.** Better in a real bank: it knows about a payment at once, also when the app is closed. It needs the
  Apple account, and here it would only be a mock deciding about mock data. The server would also have to know the demo rates.
- **Scheduling both alerts ahead of time.** A local notification can wait for a time or a place, not for a payment.
- **Remembering only the last percentage.** It cannot tell a refund followed by a payment from no change.

## Consequences

- A payment made elsewhere is noticed when the app is opened, or when iOS allows a background refresh. That may be hours later. This is
  the price of the decision, and [limitations.md](../limitations.md) says so.
- A notification that waits for the quiet hours keeps its words: the language and the percentage of the moment in which it was written.
- Everything is converted with fixed demo rates, so a budget in another currency is approximate.
- The months are Gregorian, in the time zone of the phone. Someone who flies across time zones on the first of a month can see a payment
  move to the other month.
