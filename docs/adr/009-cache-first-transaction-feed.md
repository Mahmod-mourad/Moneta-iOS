# 009 — A cache-first transaction feed with local filters

Date: 2026-12-21
Status: Accepted

## Context
The list must open with saved data, page through several accounts, and never show a list with a hole in it. The server pages one account at a time and can only search by text.

## Decision
- SwiftData over Core Data: one store per feature in a folder per person, `VersionedSchema` from version 1. A store that cannot be opened is deleted and rebuilt, because the server holds the truth.
- Each account keeps a window: the server's cursor and the oldest time paged in. The combined list only shows rows newer than the least loaded account.
- A refreshed first page that does not touch the saved rows replaces them.
- Filters and sorting run on the device, over plain values in Swift. When a filter could be wrong without older rows, the app loads them first and says how far it got.

## Alternatives considered
- **Server-side filters.** Rejected: the real backend's contract only has `q`, and they would not work offline.
- **SwiftData `#Predicate` for filters.** Rejected for now: optional and compound predicates are fragile, and filtering 10,000 values in memory is cheap and easy to test.
- **Core Data.** Not needed: no feature here uses something SwiftData lacks.

## Consequences
- Easier: the merge and filter rules are pure functions with tests.
- Harder: a narrowing filter may download the whole history (about 100 calls for 10,000 rows). Reading only the changes, as sync does for notes, would replace that.
- All saved rows are read to rebuild the list after each page that a person scrolls to. While a whole history loads, they are
  read after 5, 10, 20, 40... pages, and twice for a question, before and after paging (2026-12-24, `docs/performance.md`). Rejected: reading only the new
  page and joining it to the list in memory. It would be faster still, but the rule for what may be shown would exist twice.
