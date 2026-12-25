# ADR 035: The app opens before the server has answered

Date: 2026-12-25. Status: accepted.

## Context

At every start the app asked the server for the profile and showed nothing until it had an answer. Without a connection, or with a server that
was slow or down, a signed-in person saw an error screen. Their accounts, their transactions and the edits that were not sent yet were all on
the phone, and out of reach. "Saved data shows first" (ADR 009) was only true once the server had answered, and the Privacy screen says that data
is kept "so you can see them offline".

Two promises have to hold with any change here. What was saved for one person is never shown to the next one. And someone who asked to log out
or to delete the account was told that nothing of theirs stays on the phone.

## Decision

- **The profile is saved in the Keychain, next to the tokens.** With a session and a profile the app opens at once, and asks the server in the
  background. The answer replaces the profile. If the session has ended, the person goes to sign-in, as at any other time. Any other failure
  is not shown, because every screen says itself that its data is older.
- **A profile is only saved for the session that asked for it.** The answer may come after a log out, or after someone else has signed in. The
  token store checks that and runs the save in the same step (`TokenStore.whileCurrent`), so nothing can happen in between.
- **It goes together with the tokens, and before them.** If it cannot be removed, the session is still there too. "Log out failed" is then
  true, and another try can work. A sign-in removes what may be left, and stops if it cannot.
- **After a log out or a deletion that was not finished, the server is asked first**, as before. So the saved profile never opens the app for
  someone who asked to leave. A note about it that cannot be read counts as one.

## Rejected

- **Still waiting, but for a shorter time.** That is seconds of nothing on a bad connection, and an error screen without one.
- **Reading who it is from the access token.** The app does not look into tokens: what is in them is the server's business and may change. There
  is no name in it either.
- **Saving the profile in the person's folder, with their accounts.** The name of that folder is made from the person's id. The app would need
  the answer before it could look for it.
- **`UserDefaults`.** It is part of backups, and it can go out of step with the session.
- **One Keychain item for the tokens and the profile.** One write less. But the tokens are saved again every two minutes, and the networking
  package would have to know what a profile is.
- **A limit, such as seven days without an answer.** A real bank may want one. Here the app lock decides who may look at the phone, and the server
  decides about everything that moves money.

## Consequences

- A session that the server has ended still opens the saved data until the phone is online again. Nothing can be sent with it, and the app
  lock still applies.
- The name, the email address and the day the person joined are now in the Keychain, for this device only and readable after the first unlock
  since a restart. Like the tokens they are removed at the first start after the app was deleted and installed again (ADR 006).
- An app that was updated from an older version has no saved profile. Its first start waits for the server once more.
- What was tested: a session that is over, a slow answer, an answer after a log out, an answer for the person before, a Keychain that cannot save or
  remove, and both kinds of unfinished leaving (`SavedStartTests`, `SavedProfileTests`, `LeaveTests`).
