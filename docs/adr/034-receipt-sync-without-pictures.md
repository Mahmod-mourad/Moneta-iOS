# ADR 034: Receipts sync without their pictures

Date: 2026-12-24. Status: accepted.

## Context

Notes and budgets sync (ADR 026). A receipt has two parts: what it says, a few hundred bytes, and a picture that may show a card number, a name
or an address.

## Decision

- **The shop, the total, the day, the transaction and the time it was added are synced. The picture never is.** The server has no field for it and refuses unknown ones.
  The screen says so before the first picture is taken.
- **The last change that arrives wins.** Unlike a budget, a receipt change carries no id, so one that is sent again after a lost answer can replace a later change from another phone. Only the transaction can change after saving, and the person can see it and change it back.
- **The server never removes a receipt whose picture is on this phone**, also when it was deleted on another one. The picture is the only copy.
  A receipt that came from another phone goes when the server says so.
- **A deleted receipt stays as a hidden row, without its texts, until the server knows**, so that a list read in between cannot bring it back. The server
  remembers deleted ids, so a late change cannot either.
- **The queue only says which receipt changed.** What it says is read when it is sent, so an older change can never replace a newer one. A change that
  missed the queue, because the app was stopped in between, is found by its mark at the next start.
- **If the server refuses a receipt, it stays on the phone as the person left it, and nobody is asked.** There is nothing they could do about it.
  The next change of that receipt, or the next start of the app, sends it again.

## Rejected

- **Pictures too, encrypted with a key that the server does not have.** That is the right next step for a real app. It needs a way to move the key to a
  new phone, uploads that can go on after an interruption, and a limit on storage. None of it can be shown honestly against a mock in memory.
- **Nothing at all.** Simpler, but a new phone would not even know that there was a receipt.
- **Asking the person when two phones chose different transactions**, as for notes. A note is text that is lost. This is one tap to put right.

## Consequences

- After a log out, or on another phone, a receipt is there without its picture, and says so. **Logging out deletes the pictures for good**, and
  the question before it says so.
- The mock keeps 500 receipts per person, deleted ones included, and forgets everything at a restart. Receipts with a picture then stay on the phone and are
  not sent again until they are changed.
