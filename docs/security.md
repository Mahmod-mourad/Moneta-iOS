# Security

What was reviewed on 2026-12-24 and 25, by reading the code and running tests on the simulator. No outside penetration test was done, and
nothing was checked on a real iPhone. File protection is not enforced on the simulator, so that part is by reading only.

## Threats considered

| Threat | What the app does | What is left |
|---|---|---|
| Someone picks up an unlocked phone | Optional app lock after 30 seconds, a signature with Face ID for each transfer (the passcode does not count, and a new face needs the password), password for deleting the account | The lock is off until the person turns it on. Until then, widgets on the Home Screen and the shortcuts also show totals to whoever holds the unlocked phone. "Hide balances" or the app lock stops both ([ADR 031](adr/031-what-widgets-may-show.md)) |
| Someone uses a phone without a connection after the server has ended the session | The app lock still applies, and nothing can be sent | The saved data opens until the phone is online again ([ADR 035](adr/035-open-before-the-server-answers.md)) |
| Someone looks at the app switcher | A cover hides the app and its sheets as soon as it is not active | The system's own share sheet, photo picker and prompts are not ours to cover. The cover over the document scanner was written and never seen on a phone |
| A stolen, locked phone | Keychain items stay on the device. Exports are encrypted while locked | Accounts, transactions, notes, budgets, alert choices, what receipts say, unsent edits, the totals for widgets and event counts can be read by the system after the first unlock since a restart |
| A backup is read | A person's folder is left out of backups. Keychain items are for this device only | |
| The app is deleted and the phone passed on | The first start of a new install removes the session, the profile and the lock setting before anything reads them ([ADR 006](adr/006-keychain-storage-choices.md)) | iOS keeps the items until then. Only this app can read them |
| Another person signs in on the same phone | Folders are per person, and other folders are removed at sign-in. A request that waits for another try, a sync and a transfer of the last person are not continued in the new session | |
| The network is watched | A release build accepts only HTTPS | No certificate pinning |
| A stolen session sends money | Each transfer carries a signature from a key that stays in the phone ([ADR 038](adr/038-the-phone-signs-the-exact-transfer.md)) | It helps only against a server that insists on it. The backend does not yet, and the mock ignores it |
| A stolen refresh token | Tokens are used once. Using one twice ends the whole session (mock API) | |
| Guessing a password | 5 tries a minute at sign-in and when deleting the account (mock API) | The server is a mock |
| Text from the server tries to change what the app does | Shop names, account names and notes from another device are data: they cannot change how a question is read, and in an export they stay text | The model may pick a wrong category. The screen shows how the question was read |
| Another app or a web page opens a `moneta://` link | Only the budget list and known categories are accepted, and a link only opens a screen. It waits behind the sign-in and the lock | Any app can declare the same scheme, so nothing secret may ever go into a link |
| A picture of a receipt shows a card number, a name or an address | It is read on the phone and never sent: the server has no field for it. It is encrypted while the phone is locked, is in no backup or export, and goes at the log out, which is finished at the next start if the app was stopped | There is no second copy |
| A picture is made to do harm | Its size is checked before it is unpacked, and it is made smaller on the way. Only text of up to 600 pieces is looked at. Names lose control characters and marks that turn text around | The system's own image and text code reads the file first |
| Someone reads a notification on a locked phone | It has the category and a percentage, no amount | The category can say something about the person. They can hide previews in Settings |
| Secrets in logs | Log lines are fixed texts. Requests are logged without bodies, query values or headers that hold secrets | |

## Decisions worth knowing

- **SwiftData files keep the iOS default protection**, "until the first unlock". Complete protection would make the database unreadable
  while the phone is locked, and an open database can then fail in the middle of a write. This cannot be tested on the simulator,
  so it was not changed without a device to test on.
- **Deleting needs the password, not Face ID.** The server has to know that it is really the person, and Face ID only tells the phone.
- **A wrong password for deleting is a 403.** A 401 means "the session ended", and the app would try to renew it.

## Not covered

Jailbroken phones, a debugger attached to the app, screen recording and screenshots, certificate pinning, third-party keyboards,
and attacks on a real server.
