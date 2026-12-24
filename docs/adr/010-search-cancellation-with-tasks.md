# 010 — Search is debounced and cancelled with Swift tasks, not Combine

Date: 2026-12-21
Status: Accepted, amended 2026-12-24 (the pause is Combine now, see the update at the end)

## Context
Typing fast must send few requests, and an old answer must never replace a newer one.

## Decision
The view runs the search in `.task(id: query)`. A new query cancels the old task; the task first sleeps 300 ms, so a replaced query is usually never sent. Cancellation reaches the URL session and the retry sleeps. The result is assigned only if the task is not cancelled and the text still matches. One request per account.

## Alternatives considered
- **A Combine `debounce` publisher.** Rejected: it adds a second way of doing concurrency, and cancelling the request would still need a task handle.

## Consequences
- Easier: tests control the debounce and the order of answers.
- Harder: only the first page of each account's matches is shown.

## Update, 2026-12-24: the pause is Combine now, the request is not

The part that waits for a pause in typing is a Combine `debounce` in the view model. It turns the typed text
into `settledQuery`, and the view runs the search in `.task(id: settledQuery)`. The request, its cancellation and its
retries stay Swift tasks, for the reason above.

Why change something that worked: this is a portfolio project, many iOS teams still use Combine, and this is the one
place in the app where it fits, a stream of values over time. The person sees no difference, and nothing got faster.

| | Task that sleeps (before) | Combine debounce (now) |
|---|---|---|
| Who waits | The search itself, so waiting and searching are one function | A separate step before the search |
| Cancelling a running request | Part of the same task | Still a task; `settledQuery` goes back to nil when typing starts |
| Test | A closure that sleeps, replaced in tests | A publisher, replaced in tests by one the test drives |
| Cost | None | A second model of concurrency, and `MainActor.assumeIsolated`, because Combine does not know about actors |

If this app had no reason to show Combine, the first version would be the better choice.
