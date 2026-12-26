# ADR 023: The monthly summary is written by code, not a model

Date: 2026-12-23. Status: accepted.

## Tried

The on-device model was asked for one sentence with `{total}` and `{category}` in place of any number
(iOS 27.2 simulator, 6 runs). It wrote `{amount}` instead of `{total}` every time, and in half the runs it
added claims nobody gave it, such as that rent "stayed steady" when it was told spending went up.

## Decision

The card shows figures computed with `Decimal` and a fixed sentence chosen by code (more, less, same, or
nothing to compare).

## Rejected

- **Model text with a number check.** A check can refuse digits, but not a false claim in words.

The probe was not kept in the repo.
