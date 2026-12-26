# 014 — Transfer state machine

Date: 2026-12-22
Status: Accepted

## Context
A transfer moves money, so the screen must never reach a state the rules forbid: sending without a confirmation, confirming a price the person did not see, or changing a finished transfer. The flow has many states (draft, awaiting Face ID, submitting, pending, completed, failed, cancelled) and several failure paths.

## Decision
- One enum, `TransferState`, whose cases carry only the data that state may hold. One function, `applying(_ event:)`, returns the next state or throws `IllegalTransition`. Each state has its own small function, so the legal moves read as a table and anything not listed is refused.
- An eighth state, `outcomeUnknown`, exists for the moment after a request was sent and nobody knows if the server got it (ADR 016). The first plan had seven.
- One rule is enforced by the compiler: `ConfirmedTransfer` has a `fileprivate` initializer, and only the `ownerConfirmed` transition (same file) can make one. The code that sends a transfer accepts nothing else, so it cannot be given a transfer that did not go through a confirmation event for the quote on screen. The compiler does not know whether the device check passed: the view model emits that event only after it did, and a view model test covers it.
- A confirmation names the quote id. If the person edited a field while the Face ID prompt was open, the state is already `draft`, and the late confirmation is refused.
- The tests run every state against every event (180 pairs) against a hand-written table of the 28 legal moves.
- A pending transfer can be left for a new one (added on 2026-12-25). The server has it and settles it by itself, which a real bank can take a day for, and it is already in the transactions. Before that, the button for a new transfer was on the screen and did nothing. The app stops asking for its status then, so a transfer that is declined later shows up at the next refresh of Home or the list.

## Alternatives considered
- **Full typestate** (one struct per state, `consuming` methods, `~Copyable`). Rejected: illegal moves become compile errors, but the view model still needs one value to observe, `~Copyable` values fit badly in `@Observable`, and "every illegal transition" can no longer be tested at run time.
- **Booleans on the view model** (`isSubmitting`, `isConfirmed`). Rejected: the combinations that must never exist (confirmed and editing) can be written down.

## Consequences
- Easier: the table of moves is one screen long and tested exhaustively; the dangerous one is a compile error.
- Harder: most moves are checked at run time, not by the compiler, and the view model must handle an `IllegalTransition` (it treats it as "the screen changed, do nothing").

## Update, 2026-12-25
`restored` and `forgotten` came with [ADR 036](036-a-sent-transfer-outlives-the-app.md), and a pending transfer can be left
for a new one. The test now runs 200 state and event pairs against 31 legal moves.
