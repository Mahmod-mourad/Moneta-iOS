# ADR 032: Siri, Spotlight and Shortcuts

Date: 2026-12-24. Status: accepted.

## Context

"Show my balance", "How much have I spent this month" and "Add a note to my last transaction" should work without opening menus. Siri also
answers on a locked phone, and a shortcut can be run by an automation that nobody watches.

## Decision

- **All three need an unlocked phone** (`requiresLocalDeviceAuthentication`). On a locked one, iOS asks for the face or the passcode first. On an
  unlocked one nobody is asked, so whoever holds it gets the answer. The app lock closes that too.
- **The two answers come from the same file as the widgets** (ADR 031). So hidden balances and the app lock hold for Siri without a second
  rule, and the answer needs no network. A number that is older than a day is said with its date.
- **The answers are in the language of the phone**, also when another one is chosen in the app: Siri has the voice of the phone. The
  widgets follow the app.
- **The note opens the app with the text in the editor.** It waits behind the sign-in and the app lock. The person sees which transaction it
  is, and saves it, or not. If a sheet is open, for example with another note, the request waits until it is closed.
- **The "Seen" button of the widget needs nothing.** It only hides a warning in that widget.
- **There is no intent that moves money.**

## Rejected

- **Saving the note in the background.** Another payment may have come in, and the note would be on the wrong one without anybody seeing it.
- **Asking the bank for the balance in the intent.** It would be fresh, but the session would be used with nobody in the app, past the app lock.
- **Transactions as entities in Spotlight.** Names of shops would be in an index outside the app.

## Consequences

- With the app lock on, Siri says only that the balance is hidden.
- The words are taken in English, Arabic and German. Siri itself has no Arabic or German test here: the shortcuts were run in the Shortcuts app.
