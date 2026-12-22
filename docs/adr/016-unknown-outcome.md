# 016 — When the answer is lost: ask by key, then resend

Date: 2026-12-22
Status: Accepted

## Context
A timeout, a dropped connection, a 5xx or a body the app cannot read after `POST /transfers` all mean the same thing: the transfer may exist. Showing "failed" could make the person pay twice. Showing "sent" could be a lie.

## Decision
- The Data layer sorts every failure of the submit call into: refused (4xx with a code, no money moved), conflict (409), not sent (no session, rate limited), or unknown outcome (everything else).
- On unknown outcome the app first asks `GET /transfers?idempotencyKey=…`. Found: adopt it. Nothing there: send the same request again, with the same key, once. The lookup failing too leaves the state `outcomeUnknown`: the form is locked and a "Check status" button repeats the same two steps.
- The POST uses a 15 second timeout. The networking retry handler never retries a POST, so no retry is invisible.

## Alternatives considered
- **Let the retry handler resend POST automatically.** Rejected: it skips the lookup, hides the retry from the screen, and one more silent failure would still need this logic.
- **Treat a timeout as a failure.** Rejected: unsafe for money.
- **Poll until the status is known, without ever resending.** Rejected: if the first request never arrived, the transfer would never be made and the person would wait forever.

## Consequences
- Easier: every ambiguous case ends in a known state or an honest "we do not know yet" with one action.
- Harder: the manual check needs the mock's `lost_response` switch. Airplane mode cannot cut off a server on `localhost`.

## Changed after review
- A resend can fail too, and the first request may still be running on the server. So on the resend only a refusal that names this request ends the question. "Not sent" (a 429 or an expired session) and a 409 are treated as unknown, and the same key stays. Otherwise a slow first request could commit while the person confirms again with a new key and pays twice.
- A lookup result is adopted only if its amount and IBAN match the confirmed transfer.
- A cancelled request counts as an unknown outcome, never as "not sent".
