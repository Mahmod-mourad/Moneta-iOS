# ADR 038: The phone signs the exact transfer

Date: 2026-12-31. Status: accepted, not yet run on a real iPhone. Builds on [ADR 014](014-transfer-state-machine.md).

## Context

Until now the app asked for Face ID and got a yes or no. The compiler makes sure that nothing is sent without a yes, but only inside this app.
The bank never saw that yes, and nothing in it said which amount or which recipient was approved. A stolen session could send money without any face.

## Decision

- **A P-256 key in the Secure Enclave signs seven lines:** the name of the format, the quote, the account, the amount, the currency, the IBAN
  and the idempotency key. The bank builds the same lines from the request it gets and compares, so one changed character is refused.
  The format is shared with the backend and the React Native app, and all of them test the same example (`SigningPayloadTests`).
- **`ConfirmedTransfer` now carries the signature.** Only `ownerConfirmed` makes one, so a transfer without a signature cannot be sent, and the compiler
  checks it.
- **Face ID or Touch ID for every signature, and the passcode does not count.** The key is made with `biometryCurrentSet`. It dies when a face or
  finger is added.
- **The bank takes a new key only with the password.** So somebody who knows the passcode and adds their own face still cannot pay. The review
  screen asks for it once, in place of "Confirm". Typing it sends nothing.
- **The app asks for the owner itself and hands the answer to the key** (`LAContext`). If the key asked, a closed prompt and a dead key would be the same error.
- **The signature is saved with a transfer that has no answer** ([ADR 036](036-a-sent-transfer-outlives-the-app.md)). Sending it again needs the same bytes, and no second face.
- **Removed at log out,** when somebody else signs in, and at the first start of a new install.
- **No Secure Enclave, no transfer.** Only a debug build on the simulator uses a plain key from the Keychain, and the review says so.

## Alternatives considered

- **Keep the passcode as a way out,** as the app lock does. Kinder when a face is not recognised. Rejected: then the six digits of an unlocked phone can pay.
- **CryptoKit's `SecureEnclave.P256`.** Less code. It gives back a blob that has to be stored as a password item, with rules of its own. A `SecKey` in the
  Keychain has the rules on the key itself.
- **Sign the JSON body.** Rejected: two JSON libraries write the same request differently.
- **A module shared with the React Native app.** It has nearly the same Swift file. Rejected for now: the two repositories have no common package, and the file is short.

## Consequences

- People without Face ID or Touch ID cannot send money any more. Before, the passcode was enough.
- A transfer that was saved by an older version has no signature. The app does not send it again and asks the person to look in their transactions.
- **Signed does not mean seen.** The app writes the text on the screen and the bytes. An app that was taken over could show one and sign the other.
- The recipient's name and the reference are not signed. Only the IBAN decides where the money goes.
- The backend still accepts a transfer without a signature until both apps send one.
- The Enclave, a changed face and a locked sensor can only be seen on a phone. The steps are in [manual-checks.md](../manual-checks.md).
