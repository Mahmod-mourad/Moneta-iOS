# ADR 032: Siri, Spotlight and Shortcuts

Date: 2026-12-24. Status: accepted.

## Context

"Show my balance", "How much have I spent this month" and "Add a note to my last transaction" should work without opening menus. Siri also
answers on a locked phone, and a shortcut can be run by an automation that nobody watches.

## Decision

- **All three need the owner of the phone** (`requiresLocalDeviceAuthentication`). iOS asks before the intent runs.
- **The two answers come from the same file as the widgets** (ADR 031). So hidden balances and the app lock hold for Siri without a second
  rule, and the answer needs no network. A number that is older than a day is said with its date.
- **The note opens the app with the text in the editor.** It waits behind the sign-in and the app lock. The person sees which transaction it
  is, and saves it, or not.
- **There is no intent that moves money.**

## Rejected

- **Saving the note in the background.** Another payment may have come in, and the note would be on the wrong one without anybody seeing it.
- **Asking the bank for the balance in the intent.** It would be fresh, but the session would be used with nobody in the app, past the app lock.
- **Transactions as entities in Spotlight.** Names of shops would be in an index outside the app.

## Consequences

- With the app lock on, Siri says only that the balance is hidden.
- The words are taken in English, Arabic and German. Siri itself has no Arabic or German test here: the shortcuts were run in the Shortcuts app.
