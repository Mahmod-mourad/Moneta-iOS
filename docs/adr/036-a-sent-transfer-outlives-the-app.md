# ADR 036: A sent transfer outlives the app

Date: 2026-12-25. Status: accepted. Builds on [ADR 016](016-unknown-outcome.md).

## Context

ADR 016 settles a lost answer by asking the bank for the key of the transfer. The key was only in memory. iOS closes apps in the background
all the time, and someone who waits for an answer that does not come is likely to close the app by hand. At the next start the form was empty,
as if nothing had happened. The person sends it again, with a new key, and the bank makes a second transfer. This was the one way
left to pay twice.

## Decision

- **Saved before it is sent.** What was typed, the price, the key and the time go into one small file in the person's folder, and only then
  the first request leaves. If the file cannot be written, nothing is sent. The file goes with the answer, whatever it is.
- **At the next start the app asks and does not send.** Asking moves no money. If the bank has the transfer, the result is shown and the
  balances load again. If the bank never saw it, the Transfer tab has a mark, and its screen names the amount and the recipient. Only a tap
  sends it, with the same key, because the person may have paid some other way since.
- **It comes back as "we do not know" and as nothing else.** The state machine has one new move for this, from the empty form to
  `outcomeUnknown`. What was saved has to pass the rules again, and the price has to be for the same amount and account. So a changed file
  cannot turn into another transfer, and the initializer of `ConfirmedTransfer` stays closed to everything else.
- **"Never seen" is believed for 23 hours.** Banks forget old keys, many of them after 24 hours. After that, or when the clock was set back,
  the same answer proves nothing. The app then never sends again. It opens the form with the same fields and asks the person to look in
  their transactions first. A file that cannot be read leads to the same words.

In practice a second send hours later moves no money by itself: the price lasts five minutes, so the bank answers that it has expired, and the
person gets a new price and Face ID again.

## Alternatives considered

- **The Keychain.** It would hide the file better, but it survives the deletion of the app, does not go with the person's folder, and is a poor place
  for something that is not a secret. The key is worth nothing without the session. The recipient's name and IBAN are protected like
  the saved transactions.
- **SwiftData.** A store, a schema and a migration for one record that lives for seconds.
- **Sending it again by itself at the start, like an unsent note.** Rejected: hours later the person may have paid another way. A note that is
  synced late is harmless, a payment is not.
- **A list of open transfers.** The form is locked while one has no answer, so there is never a second one.

## Consequences

- Closing the app at any moment no longer loses the question. The unit tests cover each step, and one UI test closes the app while the bank is silent.
- The server has to keep keys for at least 24 hours. The mock keeps them as long as it runs.
- Logging out deletes the file with everything else, and so does another person signing in. Someone who does that while a transfer has no answer
  has to look in the transactions. The app does not warn about it.
- The transfer is on one phone. Another phone of the same person does not know about it.
