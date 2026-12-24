# Privacy

Moneta is a demo with made-up data. It was designed with GDPR principles in mind, such as collecting little, access,
portability and erasure. That is a design goal and not a claim of legal compliance: no lawyer has looked at it, and a real bank has
duties this project does not have.

## What is stored on the phone

| What | Where | Protected how | Removed when |
|---|---|---|---|
| Session tokens | Keychain, this device only | Readable after the first unlock since a restart (ADR 006) | Log out, account deleted, session refused by the server |
| App lock on or off | Keychain, this device only | Same | Account deleted, or turned off. A log out keeps it |
| Accounts and balances | SwiftData, one folder per person, named with a hash | iOS default: encrypted until the first unlock. Not in backups | Log out, account deleted, another person signs in |
| Transactions | Same folder | Same | Same |
| Categories the person accepted | JSON in the same folder | Encrypted while the phone is locked. Not in backups | Same |
| Event counts, 14 days, no text and no amounts (ADR 024) | JSON in the same folder | Encrypted until the first unlock. Not in backups | Same, or after 14 days |
| Health reports from MetricKit, about the app and not a person | `Moneta/Diagnostics` | Same as the counts | Not at log out |
| Language, on-device model on or off | `UserDefaults` | iOS default | When the app is deleted |
| An export | Temporary folder | Encrypted while the phone is locked. Never in backups | When the person leaves the Privacy screen, logs out, or next signs in |

An expired session keeps the saved data, so the same person finds it again. It goes when someone else signs in.

## What leaves the phone

- Requests to the bank's server, which is the mock API in this project: sign-in, accounts, transactions, transfers, and the
  password again when an account is deleted. A debug build talks plain HTTP to `localhost`. A release build accepts only HTTPS.
- Nothing else. There is no analytics service, no crash service, no ads and no tracking.
- The AI features run on the device. Questions and answers are not saved and not sent. There is no server provider.
- When the person shares an export, it goes where they send it. The app cannot take it back or protect it there.

## Export (Settings > Privacy)

The JSON file has the profile, the accounts, every transaction, the settings and the event counts. Amounts are text, so that
no reader rounds them. The PDF has the profile, the accounts and the transactions, in the language of the app.

- If rows are missing, or the bank could not be reached, both files say so, and the screen does too.
- Transfers are in it as the transactions they made. Names and IBANs of recipients from the transfer records are not listed
  separately, because the app has no request for a list of transfers.
- Category names in the PDF are the server's words, not translated.

## Deleting the account

1. The person enters the password again. An unlocked phone is not enough.
2. The server deletes the profile, accounts, transactions, transfers and every session. It refuses while a transfer is
   still on its way.
3. Only when the server confirms does the app remove its own data and return to the sign-in screen.

If the server does not answer, the app says that the account may still exist and removes nothing. A real bank must keep some
records for years, for example against money laundering, so it could not delete everything as this mock does. The mock keeps
its data in memory: a restart brings the demo person back.

## Not covered

Consent records, a privacy policy, correcting data, restricting its use, a contact for requests, and the rules for keeping
records. The deletion on the server is a mock.
