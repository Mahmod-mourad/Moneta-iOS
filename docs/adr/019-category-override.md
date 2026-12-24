# ADR 019: An accepted category is an override, not an edit

Date: 2026-12-23. Status: replaced by [ADR 026](026-offline-edits-and-sync.md).

## Context

Module 12 lets the person accept a suggested category. A transaction is a record from the server and is
never edited, and the cached copy is rewritten on refresh and deleted if the store cannot be opened.

## Decision

Transactions keeps `transaction id -> category` in its own JSON file in the person's folder, and lays it
over rows when it reads them (the list, filters, details and search results). Log out removes it.

## Rejected

- **Change the cached row.** The next refresh writes the server's value back.
- **A second SwiftData store.** It adds a schema and migrations for one small dictionary that is never
  queried.

## Consequences

The choice stays on this device only. Server search still matches the server's category, so searching for
the new name does not find the row unless the text also matches something else. A damaged file is logged
and ignored, and the choices in it are lost. A file that only cannot be read at the moment is
kept: saving fails with a message instead of overwriting it.
There is no undo for an accepted category yet, other than logging out, which clears them all.
