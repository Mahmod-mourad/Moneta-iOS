# Privacy

Moneta is a demo with made-up data. It was designed with GDPR principles in mind, such as collecting little, access,
portability and erasure. That is a design goal and not a claim of legal compliance: no lawyer has looked at it, and a real bank has
duties this project does not have.

## What is stored on the phone

| What | Where | Protected how | Removed when |
|---|---|---|---|
| Session tokens | Keychain, this device only | Readable after the first unlock since a restart (ADR 006) | Log out, account deleted, session refused by the server |
| Name, email address and the day the person joined | Keychain, this device only | Same | Together with the tokens ([ADR 035](adr/035-open-before-the-server-answers.md)) |
| That a log out or a deletion was asked for | Keychain, this device only | Same | As soon as it is finished, refused, or the person is signed in again |
| App lock on or off | Keychain, this device only | Same | Account deleted or not known to the server any more, or turned off. A log out keeps it |
| Accounts and balances | SwiftData, one folder per person, named with a hash | iOS default: encrypted until the first unlock. Not in backups | Log out, account deleted, another person signs in |
| Transactions | Same folder | Same | Same |
| Notes, tags and own categories, and edits not sent yet | SwiftData in the same folder | Encrypted until the first unlock. Not in backups | Same. Edits that were not sent are lost then |
| A transfer that has no answer yet: recipient, IBAN, amount, reference, its key and its signature (ADR 036, 038) | JSON in the same folder | Encrypted until the first unlock. Not in backups | As soon as the bank answers, log out, account deleted, another person signs in |
| Budgets, alert choices and which alerts were given | SwiftData and a JSON file in the same folder | Encrypted until the first unlock. Not in backups | Same. Every notification, shown or waiting, is taken back at a log out, also from the lock screen, and when the session ends |
| Receipts: shop, total, day, which transaction, and when it was added | SwiftData in the same folder | Encrypted until the first unlock. Not in backups | Deleted by the person (a row with only an id stays until the server knows), log out, account deleted, another person signs in |
| Pictures of receipts, without place and time of the photo | JPEG files in the same folder | Encrypted while the phone is locked. Not in backups | Same. There is no other copy ([ADR 034](adr/034-receipt-sync-without-pictures.md)) |
| Totals for widgets and Siri: all accounts together, this month's spending, each budget's limit and what is spent, and which warnings were seen (ADR 031) | JSON in the folder shared with the widgets | Encrypted until the first unlock. Not in backups. Without any number when balances are hidden or the app lock is on | Log out, session ended, account deleted, another person signs in |
| Event counts, 14 days, no text and no amounts (ADR 024) | JSON in the same folder | Encrypted until the first unlock. Not in backups | Same, or after 14 days |
| Health reports from MetricKit, about the app and not a person | `Moneta/Diagnostics` | Same as the counts | Not at log out |
| A report as PDF and CSV | Temporary folder | Encrypted while the phone is locked. Never in backups | When its preview closes, the person leaves Reports or logs out, and at every start of the app |
| Language, on-device model on or off, balances hidden or not | `UserDefaults` | iOS default | When the app is deleted |
| An export | Temporary folder | Encrypted while the phone is locked. Never in backups | When the person leaves the Privacy screen or logs out, also from the lock screen, and at every start of the app |

An expired session keeps the saved data, so the same person finds it again. It goes when someone else signs in.

Deleting the app deletes its files. iOS keeps the Keychain items, so the first start of a new install removes them before anyone is
signed in ([ADR 006](adr/006-keychain-storage-choices.md)).

## What leaves the phone

- Requests to the bank's server, which is the mock API in this project: sign-in, accounts, transactions, transfers, notes, tags and own categories, budgets, what receipts say (shop, total, day, transaction, when it was added), and the
  password again when an account is deleted. A debug build talks plain HTTP to `localhost`. A release build accepts only HTTPS.
- Pictures of receipts never leave the phone. Their text is read on it.
- When notifications can be registered, iOS gives the app a device token. The app sends it nowhere.
- The privacy manifest lists no collected data, because the only server is the mock on the same computer. A real bank would have to
  declare the email address, the payments, the notes and the receipts, which say what was bought where.
- Nothing else. There is no analytics service, no crash service, no ads and no tracking.
- A question on the Ask screen is read on the device first. When the phone cannot read it, the person can send it to the bank's assistant with a button.
  Then the question and the time zone leave the phone ([ADR 039](adr/039-the-bank-assistant-is-asked-by-hand.md)). Questions and answers are not saved on the phone.
- Everything else with a model runs on the device.
- When the person shares an export or a report, it goes where they send it. The app cannot take it back or protect it there.

A widget on the Lock Screen and a budget notification on a locked screen show the category and the percentage, and never an amount.

## Export (Settings > Privacy)

The JSON file has the profile, the accounts, every transaction with the bank's description and the person's note and tags, the budgets, what receipts say, the language and on-device model settings, and the event counts. Amounts are text, so that
no reader rounds them. The PDF has the profile, the accounts, the budgets, the receipts and the transactions with notes and tags but without the description, in the language of the app.

- If an account or rows are missing, or the bank could not be reached, both files say so, and the screen does too.
- A transfer that has no answer yet is not in it.
- Transfers are in it as the transactions they made. Names and IBANs of recipients from the transfer records are not listed
  separately, because the app has no request for a list of transfers.
- The PDF has category names in the language of the app. The JSON has the server's words.
- Receipts are listed with shop, total and day. Their pictures are not in the export.
- The alert choices (which alerts, quiet hours) are not listed.
- Health reports, the app lock setting and the "Hide balances" choice are not listed. A category the person chose is the category of its transaction.

## Deleting the account

1. The person enters the password again. An unlocked phone is not enough.
2. The server deletes the profile, accounts, transactions, notes, budgets, receipts, transfers and every session. It refuses while a transfer is
   still on its way.
3. When the server confirms, the app removes its own data and returns to the sign-in screen.

There is one other case in which the phone is cleared: the server does not know the session any more. The account may be gone
already, because the answer to an earlier try was lost, or only the session has ended. The app then does not say that the account
was deleted (ADR 025).

If the server does not answer, the app says that the account may still exist and removes nothing yet. It remembers that the
person asked. If the server then no longer knows the session, now or at the next start, the app removes the data and turns the
app lock off. If the person is still signed in, the note is dropped. A real bank must keep some
records for years, for example against money laundering, so it could not delete everything as this mock does. The mock keeps
its data in memory: a restart brings the demo person back.

## Not covered

Consent records, a privacy policy, correcting data, restricting its use, a contact for requests, and the rules for keeping
records. The deletion on the server is a mock.
