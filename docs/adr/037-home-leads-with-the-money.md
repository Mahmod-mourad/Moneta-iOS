# ADR 037: Home leads with the money, and red means danger

Date: 2026-12-25. Status: accepted.

## Context

Home had grown with every feature. It began with a card that showed the name and the email address, went on with one outlined box per account, and
ended in a column of equal buttons for budgets, reports and Ask Moneta. There was no transaction on it and no main action. People open a
bank app for exactly those: how much is there, what happened, and send some.

Red had three meanings: a payment, "Delete" and "Limit reached". With every coffee in red, a warning does not stand out.

## Decision

- **The order is the order of the questions.** The total, "New transfer", the accounts, this month's spending and the fullest budget, then the five
  newest transactions. The name is one line, and the rest of the profile is in Settings.
- **A row says something before it is opened.** Reports shows what was spent, Budgets shows the one nearest to its limit. An account opens its own transactions.
- **One kind of card,** without an outline, on a slightly darker page, like the groups of a system list. With Increase Contrast the outline comes back.
- **Red is for danger:** deleting, a refusal, a limit that is reached, an account below zero. A payment has the color of the text and a minus sign. Money
  that comes in is green and has a plus sign. A budget close to its limit is amber, and so is a
  transfer without an answer, because nothing has gone wrong yet. No color stands alone: each has a sign, a symbol or a word.
- **The app puts Home together** (`HomeScreen`). The accounts, transfers, reports, budgets, insights and transactions features each hand it one view and know
  nothing of each other. The numbers come from the same code as the widgets (`MonthNumbers`), so both say the same.

## Alternatives considered

- **Tabs for budgets and reports.** Six tabs do not fit, and iOS hides the last ones behind "More".
- **A chart on Home.** It looks good in a picture. The amount answers the question faster, and Reports has the charts.
- **Red payments, as in many bank statements.** They are read as errors when everything else in the app that is red is one.

## Consequences

- Home loads the newest transactions and the budgets too. Both show what is saved first, so nothing waits for them.
- Every picture of a component was taken again, because the background and the card changed.
- The buttons for developers moved to the end of Settings. They are only in debug builds, as before.
