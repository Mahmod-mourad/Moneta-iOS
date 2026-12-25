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

## Changed after a second review (2026-12-25)
- The "Check status" button did repeat both steps, but it read the answer to the second request like the answer to a first one. After a 429, an ended session or a changed balance it said that nothing was sent and went back to the review, and the next confirmation got a new key. A busy bank makes that likely: it is slow with the first request and refuses the second one. Now the button and the automatic try use one function with one rule.
- One 409 does end the question: a price that has expired. The server takes it from nobody any more, so the first request cannot get through either, and the person gets a new price to confirm. Without this they could not leave the screen. A changed balance stays unknown, because the first request may be what changed it. That lasts five minutes at most, until the price has expired.
- What the server has to promise for this: it saves the key in the same step as the transfer, it looks for the key before it looks at anything else, and it never handles two requests with the same key at the same time. The mock does all three. A server that answers "still working on it" with a 409 is fine too, because that is not an expired price.
- The key is saved before the first request now, so it survives a restart of the app: [ADR 036](036-a-sent-transfer-outlives-the-app.md).
