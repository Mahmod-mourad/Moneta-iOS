# Moneta domain glossary

The words this project uses, and what each one means here. Use these names in code, tests and docs. If a word changes meaning, change it here first.

## Money and banking

**Money**
An amount plus its currency, for example 12.50 EUR. The amount is always a `Decimal`, never a `Double`. Two `Money` values in different currencies are never added.

**Currency**
One of EUR, USD, EGP, AED, SAR (ISO 4217 code). Decides the symbol and the number of decimals when a `Money` is shown.

**Account**
A place where money is held, such as "Main account" or "Savings". Has a currency and a balance. Mock data only.

**Transaction**
One movement of money on one `Account`, with an amount (positive in, negative out), a `Category`, a date and a description. A transaction is a record of something that happened, so it is never edited, only corrected by a new one.

**Transfer**
Moving money from one `Account` to another, or to a recipient. Produces two `Transaction`s, one out and one in. Needs the person's explicit confirmation.

**Quote**
The server's price for one transfer: the rate, the fee and the amount that leaves the account. It lasts five minutes, works once, and only while the account balance stays the same. What the person sees and confirms is this quote.

**Idempotency key**
A random id made once when the person confirms a quote. Every retry of that confirmed transfer sends the same key, so the server can tell "the same transfer again" from "a new transfer" and never moves money twice. A new confirmation makes a new key.

**Outcome unknown**
The state after a transfer request whose answer was lost. The transfer may or may not exist. The app asks the server by key before it sends anything again, and the form stays locked until it knows.

**Budget**
A spending limit for one `Category` over a period (for example 200 EUR for Groceries in December). Compared with the sum of that category's `Transaction`s.

**Category**
A label that groups transactions (Groceries, Rent, Salary). One transaction has one category.

**Annotation**
What the person added to one `Transaction`: a note, tags and their own category. It has a version and is kept by the server too. The bank's part of the transaction is never edited.

**Edit**
A change to an annotation that is saved on the phone and waits to be sent. It is pending, needs a decision (changed in two places) or was refused.

**Base currency**
The currency the total on Home is shown in: EUR. Balances are converted with fixed demo rates.

**Feed**
The combined transaction list of all accounts, newest first, with no holes.

**Window**
How far back one account's saved history reaches, plus the server's cursor for the next older page.

**Horizon**
The time before which the feed shows nothing, because some account is not loaded that far yet.

**Backfill**
Loading all older pages so that a filter or a sort sees the whole history.

## Budgets

**Budget**
A limit per calendar month for one category. There is at most one per category.

**Progress**
What was spent of a budget this month: payments minus refunds, never below zero, converted with the demo rates.

**Near and reached**
The two levels worth an alert. Near is a percentage the person chooses (80% at first). Reached is the whole limit.

**Alert**
A notification about one budget, one level and one month. Given once, and taken back when it stops being true.

**Quiet hours**
The part of the day in which no alert is shown. One that comes up then waits for the end.

## Reports

**Period**
A week, month, quarter or year of the calendar. One that is going on ends today and is compared with the same days of the one before.

**Left over**
Income plus refunds minus spending. Transfers count in none of them.

**Refund**
Money that comes back in a category other than Income and Transfer. It is a line of its own.

## Outside the app

**Glance**
The totals that widgets and Siri may show, saved in a file that the app shares with its widgets.

**Hidden**
Balances are left out of the glance, because the person hides them or uses the app lock.

**Warning**
A budget that is near or has reached its limit, in the widget. It can be marked as seen.

## Sign-in and security

**Session**
The period between signing in and logging out, or the server ending it. It is held as a pair of tokens.

**Access token**
The short-lived (2 minute) proof sent with each request.

**Refresh token**
The longer-lived, single-use key that buys a new pair. The server refusing it ends the session.

**Silent refresh**
Renewing the access token and repeating the request without the person noticing. Requests that fail together share one refresh.

**App lock**
A screen that hides the app until the device owner is confirmed again. On after 30 seconds in the background, and at launch. It hides the screen; it does not encrypt data.

**Device-owner authentication**
Face ID or Touch ID with the device passcode as fallback.

**Privacy cover**
The blank view with a lock shown while the app is not active, so the app switcher shows no account data.

## Code structure

**Feature**
One user-facing capability (Settings, later Accounts, Transfers, Budgets), built as one Swift Package with `Presentation/`, `Service/`, `Domain/` and `Data/` folders and a single public facade. See ADR 001.

**Use case**
One thing a person can do, written as one small type with one `execute` method ("load language", "change language", later "create transfer"). Holds the rules; views and view models only call it.

**Facade**
The only public type of a feature. Everything else in the package is internal.

**Composition root**
The one place (`AppEnvironment`) that creates the objects and connects them. See ADR 002.

## Receipts

**Receipt**
What a person kept from one piece of paper: the shop, the total and the day they confirmed, a picture, and the `Transaction` it belongs to, if there is one. It never changes a transaction and never moves money.

**Candidate**
A value that was read from a picture and may be right, with a certainty (clear, please check, only a guess). It becomes part of a receipt only when the person saves it.

**Match**
A transaction that fits a receipt by amount and day. It is offered and never chosen by the app.
