# ADR 026: Notes, tags and categories are edited offline and merged field by field

Date: 2026-12-24. Status: accepted. Replaces ADR 019.

## Context

A person writes on a transaction in the metro and expects it to be there later, on every device. The phone and the server can
then both change the same transaction before they meet. Until now an accepted category lived in a file on one phone.

## Decision

- **What can be edited offline:** a note, tags and the category of a transaction. **Transfers cannot.** A transfer depends on a
  balance, a rate and a Face ID check that may be out of date when the connection returns, and a payment that leaves hours later
  without the person looking is worse than an error now. The transfer form says that it needs a connection.
- **Every edit is saved as an operation before anything is sent** (`SyncQueue`, SwiftData): id, order, time, tries, state,
  the fields that changed and the note's old text. It survives a killed app. `SyncEngine` is an actor that runs one sync at a time: bring in the
  server's changes, then send the edits in order. After a failure it waits 2 seconds, then twice as long each time up to 5 minutes, with
  some randomness.
- **The server decides if an edit is based on the newest copy.** The app sends `If-Match: "<version>"`. A 409 comes with the
  server's copy, and the app merges and tries again.
- **Merging compares three copies** (what the person started from, theirs, the server's), field by field:
  - only one side changed a field: that change wins;
  - category changed on both sides: the last one to arrive wins, because it is one tap to change back;
  - tags: additions and removals of both sides are combined;
  - a note changed on both sides to different texts, or more than 10 tags after combining: **the person is asked**.
- **A repeated edit is not applied twice.** The edit's id goes with every try (`Idempotency-Key`), and the server remembers the last 20
  per transaction. If the answer to an edit is lost, the phone usually sees its own values in the changes it reads first, and is done.
  If someone else has changed the transaction since, the id is what stops the second try from undoing that.
- **An answer counts only for what was on screen.** If the other version changed while the person was choosing, nothing is
  replaced and they are asked again. The screen counts the runs that ended and does not compare the status, because a fast run starts and
  ends between two frames. A UI test that failed at random found that the old version could stay on screen. "Try again" on a refused edit sends it as it was written, so a change from elsewhere leads to a question.
- **`Packages/Sync` knows nothing about notes.** It depends on `Core` only. A feature registers a `SyncParticipant` that can pull and
  push its own kind of document. Budgets (module 7) and receipts (module 10) are the others.

- **One feature that cannot be read does not stop the others** (added with budgets, module 7). Before, a server without `/budgets` would
  have kept every note from being sent. A feature whose changes could not be read sends nothing in that run. Without a connection or a
  session the whole run ends.

## Rejected

- **Last writer wins for notes.** It needs no screen, but it silently deletes a text that someone wrote.
- **Only the version, without an id for the edit.** This was the first design. The version says that something changed, not whether this
  edit was part of it. A test of a lost answer followed by a change elsewhere showed the edit being applied a second time.
- **A clock to decide who was last.** Phone clocks are wrong, and can be set by hand.
- **CRDTs.** They would merge the letters of two notes into a text nobody wrote, and need the whole history of each note.
- **The engine inside `Core`, or inside Transactions.** `Core` has no business meaning and this has its own store and rules. Inside
  Transactions, Budgets would have to import another feature.
- **Reading everything on every sync instead of `GET /changes`.** Simple, but it grows with the history and cannot say what is new.

## Consequences

- An edit that waits for a decision, or that the server refused, holds back only its own transaction.
- The server searches only the bank's words. The app adds matches in the notes of rows that are saved on the phone, so an old row
  that was never loaded is not found by its note.
- If a note was saved, its answer was lost, and someone else rewrote it before the next try, the person is asked although nothing is
  really in conflict. That is one question too many, and nothing is lost.
- More than 20 changes to one transaction between a lost answer and the next try push the id out, and the edit can then be applied
  again. That is a limit of memory on the server, chosen because it takes other devices to reach it.
- A server error (5xx) on one edit holds back only that transaction in this run.
- After the server restarts it does not know the cursor (410), and the app reads every annotation again.
- **Background refresh is a request, not a promise.** iOS decides if and when it runs, and never after the person closed the app by
  swiping. A sync there works only while the app is still in memory: a cold start in the background does nothing,
  because the session is not restored before the app is opened. The simulator cannot schedule it, so it has not been seen running.
- The queue file can be read after the first unlock, like the database, because a sync may run with a locked phone. The old category
  file had complete protection.
- Logging out deletes edits that were not sent. So does someone else signing in on the same phone. A person's sync stops as soon
  as the server ends their session, before anyone else can sign in, and goes on if the same person comes back. A request that gets a 401
  is not repeated with another person's session.
- Going on writing while a conflict waits is allowed. The question then covers all the edits of that transaction, and the choice
  replaces them with one edit in a single save.
- An edit is compared with what the person saw when the editor opened, not with what is there when they save. Otherwise a note that
  arrived in between would count as removed by them.
- There is no permanent "synced" badge on the list. The list says when something waits, is being sent, needs a decision or could not be
  read. A transaction with a note says "Saved with your bank" on its own screen.
