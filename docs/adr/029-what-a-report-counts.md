# ADR 029: What a report counts, and how it is drawn

Date: 2026-12-24. Status: accepted.

## Context

Reports show totals for a week, month, quarter or year. A total that is slightly wrong looks exactly like a right one, and a person may
send it to somebody. The history can have 10,000 rows, several currencies, refunds, and rows that could not be read.

## Decision

- **One report per currency, never a sum over currencies.** The transactions have no rate of their day, and the demo rates are today's.
  With two currencies there is a switch.
- **Transfers are left out. A refund is a line of its own** and does not lower the spending, as in Ask Moneta (ADR 020). What is left over
  is income plus refunds minus spending. Budgets do count refunds (ADR 027), and the screen says so under them.
- **If one transaction or one account is missing, there are no numbers at all**, only the reason and a way to try again.
- **A period that is going on is compared with the same days of the one before.** Otherwise each month looks cheap until its last day.
  A quarter is compared with as many days as have passed, because its months are not equally long.
- **Pure functions work it out, in an actor.** Finished reports are kept per period and day. They are dropped each time the screen opens,
  the app comes back, or the person pulls down, because a payment can arrive at any time. An answer from before that is not kept.
- **Bars for categories, not a ring.** Lengths are easier to compare than angles, no category needs a colour of its own, and the names
  stand beside the bars, also in Arabic. At the largest text sizes a list replaces the bars.
- **`Double` only for the length of a bar.** Every number that is written comes from the `Decimal`.

## Rejected

- **Everything converted to euros.** One number is nicer, but for last year it would be made with today's rate and be wrong without saying so.
- **Totals from the server.** The mock could add them up, but then a report would not work offline, and it could differ from the list.
- **Totals kept in SwiftData.** They would have to follow every edit, sync and refund. Working out a year from 10,000 rows over two years takes 34 ms in a
  Debug build ([performance](../performance.md)), so there is nothing to save.

## Consequences

- Two currencies cannot be compared on one screen.
- The app does not know when an account was opened. If the bank's history begins inside the period before, that one looks too cheap. The mock
  has 18 months, so this happens in the comparison of a year.
- Budgets in an older month are compared with the limits of today, because old limits are not stored, and payments in another currency are
  converted with the rates of today. The screen and the PDF say so.
- Reports use the same history as Ask Moneta, so the first year may take as long as loading it from the bank.
