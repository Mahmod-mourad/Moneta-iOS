# 010 — Search is debounced and cancelled with Swift tasks, not Combine

Date: 2026-12-21
Status: Accepted

## Context
Typing fast must send few requests, and an old answer must never replace a newer one.

## Decision
The view runs the search in `.task(id: query)`. A new query cancels the old task; the task first sleeps 300 ms, so a replaced query is usually never sent. Cancellation reaches the URL session and the retry sleeps. The result is assigned only if the task is not cancelled and the text still matches. One request per account.

## Alternatives considered
- **A Combine `debounce` publisher.** Rejected: it adds a second way of doing concurrency, and cancelling the request would still need a task handle.

## Consequences
- Easier: tests control the debounce and the order of answers.
- Harder: only the first page of each account's matches is shown.
