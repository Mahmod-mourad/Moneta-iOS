# 025 — Export and deletion: a Privacy feature that knows no other feature

Date: 2026-12-24
Status: Accepted

## Context
A person must be able to take their data with them and to delete their account. The data is spread over Auth, Accounts,
Transactions, Insights, Settings and the event counts. Features may not depend on each other.

## Decision
- A `Privacy` package makes the files and shows the screen. It gets one closure that returns plain `PersonalData`. The app collects
  that from the features' facades (`PersonalDataCollector`).
- The PDF is drawn in the presentation layer, because pages need UIKit, and handed to the use case as a closure.
- Deleting the account lives in Auth, because it is about the session. The app puts Auth's view at the end of the Privacy screen.
- The server deletes first. Nothing is removed from the phone until it confirms. If the session is unknown to the server, the phone
  is cleared too, since the person asked for that, but the app does not claim that the account is gone.
- The export is JSON with a format version, and a PDF drawn as real text. Amounts are strings.

## Alternatives considered
- **The server makes the export.** Usual for a real bank, and it would have the transfer records too. Rejected: the mock API would
  need a file job, and settings and event counts exist only on the phone.
- **CSV.** Opens in a spreadsheet, but one table cannot hold a profile, accounts and settings, and spreadsheets guess number formats.
- **Delete on the phone first.** Rejected: if the server then fails, the person believes that the account is gone.
- **Face ID instead of the password.** Rejected: it tells the phone who is there, not the server.

## Consequences
- Easier: Privacy is tested with made-up data and no network.
- Harder: a new feature that stores something must be added to `PersonalDataCollector` by hand. Nothing fails if it is forgotten.
- The whole history is loaded for an export, so it takes as long as loading 10,000 rows does.
