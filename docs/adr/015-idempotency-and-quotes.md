# 015 — Idempotency key per confirmed quote

Date: 2026-12-22
Status: Accepted

## Context
A network drop after "Send" can leave the app not knowing if the transfer exists. Sending again must never move money twice, and an edit must never be mistaken for a retry.

## Decision
- The server prices a transfer first (`POST /transfer-quotes`): rate, fee, the amount that leaves the account. A quote is valid for five minutes, once, and only while the account balance does not change. The transfer then names its quote.
- The app makes one `Idempotency-Key` (a UUID) when the person passes Face ID for a quote, and every retry of that confirmed transfer sends the same key. The key travels in a header. The lookup by key uses a query, so the mock's log line holds the path only, not the query.
- The server remembers only successful creations, per user and key, for 24 hours, together with a hash of the request. The same key and body returns the same transfer (200, `Idempotent-Replayed: true`). The same key with another body is 422.
- A 422 refusal moved no money, so it is not remembered. A 409 means the balance moved: the app gets a new quote, the person confirms again, and that is a new key.

## Alternatives considered
- **A key per screen or per draft.** Rejected: edit the amount, tap Send again, and the old transfer would be replayed.
- **Detect duplicates by content** (same amount, recipient, minute). Rejected: it blocks a real second payment of the same rent.
- **Remember rejected requests too.** Rejected: a fixed request with the same key would keep failing for 24 hours.

## Consequences
- Easier: retry is always safe, and the mock's debug list shows `replays` per key, which makes the manual check visible.
- Harder: the server needs a quote store and a mutable ledger. A key kept only in memory is lost if the app is killed during an unknown outcome (changed later: the key is saved now, [ADR 036](036-a-sent-transfer-outlives-the-app.md)).
