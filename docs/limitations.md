# Known limitations

What the app does not do, and what nobody has checked. The five that matter most are in the [README](../README.md).

## Not tried yet

- The checks that need a person or a real iPhone ([manual-checks.md](manual-checks.md)) **have not been done**, and no German speaker has read the German texts.
- Tested on iOS 27 simulators only. The deployment target is iOS 26, which has not been run, and nothing has been run on a real device.
- VoiceOver has not been run. Apple's accessibility audit (`performAccessibilityAudit`) runs in the UI tests, on each screen as it opens and in the main test once more after one swipe: Home, Transactions, the transfer form, review and result, Settings, Privacy, Ask Moneta, transaction details, the conflict screen, Budgets, Reports and Receipts. It passes, with exceptions that hide a real defect of the same kind in the same place: "text does not grow" on lists and forms at the normal size (the largest size is checked for it), contrast and clipping of what is partly under a bar, clipping without a name on Transactions (the system's search field) and in the form of a receipt, and a list of captions by their text that the pictures show whole. In Arabic, text that the audit finds in the picture but not in the app is only printed. Every rule is in `MonetaUITests/ScreenAudit.swift` or beside its test, with the reason.
- No audit covers sign-in, the launch error, the lock screen, the filter sheet, the sheet that deletes the account, the note editor, an answer of Ask Moneta, the other results of a transfer, the PDF preview, the sheets of a receipt, empty and offline states, the diagnostics screen and the widgets.
- Landscape is enabled but only the lock screen and Reports have been checked in it.
- Offline banners and new error banners are not announced to VoiceOver.
- The component snapshots are for the iPhone 18 Pro simulator with iOS 27.2 and English as the only language of the device, and also pass on the iPhone 17e. Other systems were not tried. `DSTextField` and the loading spinners are not in them.

## Session, lock and data

- iOS keeps the Keychain when an app is deleted. The session stays there, unused, until the app is installed again, and the first start removes it ([ADR 006](adr/006-keychain-storage-choices.md)).
- Designed with GDPR principles in mind, which is not a claim of legal compliance. What is and is not covered is in [privacy.md](privacy.md), and the threats considered are in [security.md](security.md).
- Without a connection the app cannot know that the server has ended the session, so it still opens with the saved data until it is online again. The app lock applies, and nothing can be sent ([ADR 035](adr/035-open-before-the-server-answers.md)).
- The app lock protects the screen, not the stored data. The passcode fallback screen has not been exercised.
- Logging out removes the session from the device first and then tells the server. If the server is unreachable or the app is closed at once, the server is not told, and the session ends there when it runs out.
- "Hide balances" covers the amounts in the app, widgets and Siri. They stay visible where a transfer is approved and on its result, in fields one fills in, on the picture of a receipt, and in exported files.

## Transfers

- Every transfer is signed with a key that only Face ID or Touch ID opens ([ADR 038](adr/038-the-phone-signs-the-exact-transfer.md)). It has never run on a real iPhone: the simulator has no Secure Enclave, so there the key is a plain one. The mock API on `main` ignores the signature, and the backend checks it when it is there.
- Without Face ID or Touch ID there are no transfers. The passcode is not enough.
- A transfer without an answer is saved and comes back after a restart ([ADR 036](adr/036-a-sent-transfer-outlives-the-app.md)), but logging out deletes it, and the app does not warn about that. Another phone of the same person does not know about it.
- Transfers work with the mock and with the backend, on this Mac only. No server is public. The mock keeps its data in memory, never prunes old transfers, and has no rate limit on transfers.
- The limit (5,000 EUR equivalent), the fee (0.5%, minimum 1.00, only across currencies) and the rates are made up.
- What the phone says when it has no face, no passcode or a locked sensor is covered with stand-ins, not with the real sensor.
- VoiceOver now hears screen changes and notices (added after review), but it has not been run on a device. The IBAN, amount and email fields are written left to right in Arabic. The accessibility audit covers the transfer screens at the largest text size. Dark mode and landscape were not checked on the transfer screens (the design system components were, in the snapshots).

## Accounts, transactions and sync

- If the server sends a transaction whose amount or currency cannot be read, the transaction list skips that row without telling the person. Home shows a warning instead when an account balance is unreadable. This is covered by tests, and the mock server never sends such a row.
- Search shows the newest matches only (up to 50 per account), and says so.
- Searching for a word in a note finds only rows that are saved on the phone, because the server searches the bank's words.
- A filter or a sort may first download the whole history.
- Exchange rates are fixed demo values.
- Notes, tags, categories, budgets and what receipts say sync with the server ([ADR 026](adr/026-offline-edits-and-sync.md), [ADR 034](adr/034-receipt-sync-without-pictures.md)). Transfers are never queued offline. Logging out drops edits that were not sent. Background refresh is asked for, but it has never been seen running: the simulator cannot schedule it, and it only works while the app is still in memory.

## Budgets and reports

- Budget alerts are worked out on the phone. A payment is noticed when the app is opened, or in a background refresh if iOS allows one, so an alert can be hours late ([ADR 027](adr/027-budget-alerts-on-the-phone.md)). A real push from a server needs a paid Apple account: nothing sends one. On the simulator, a visible push arrives and its tap opens the budget (`xcrun simctl push`). The link of a transfer is tested, and a push with it (`docs/push/transfer.apns`) has not been tapped yet. A silent push that starts a sync is written but has never been seen working: `simctl` refuses a payload without visible text.
- Budgets in another currency than the payment use the fixed demo rates.
- Reports: one report per currency, because old rates are not known. Budgets in an older month are compared with the limits of today. Working out a year from a history of 10,000 rows over two years took 34 ms in the simulator in a Debug build; scrolling it costs as much CPU as with 120 rows. Dropped frames were not measured.
- In Ask Moneta and Reports, spending leaves out transfers (Ask Moneta counts them if you ask) and a refund does not lower it. Budgets do count refunds ([ADR 020](adr/020-model-never-computes-money.md)). If one transaction or one account cannot be read, for example because of its currency, Ask Moneta shows no figure for any period it touches (for an account: for every period), and the last-month card disappears without a message.

## Ask Moneta and suggestions

- Ask Moneta understands few ways of asking, on purpose: a word it does not know means "I did not understand" and no figure. In the last measurement (one run in the simulator, on questions I wrote and had already seen before the final design, so not a blind test; `ModelEvaluation`, [ADR 018](adr/018-on-device-model-and-arabic.md)) the rules and the model together answered 6 of 21 money questions, refused the 9 other requests, and gave no wrong answer. Code refused all 9 before the model was asked. Arabic uses the fixed rules only, because Apple's model does not list Arabic. They know Standard Arabic, Egyptian and the most common Gulf words, which nobody from the Gulf has checked.
- Category suggestions were scored on 120 names I invented, not on bank data ([ADR 022](adr/022-category-suggestion.md)).
- A suggestion waits 4 seconds for the model. The first model request took about 4 seconds in the simulator, so the first suggestion may use keywords only.
- The on-device model has only been run in the simulator. Its memory and energy use were not measured.

## Receipts, widgets and shortcuts

- Receipts: the camera was never used, because the simulator has none. The UI tests hand a picture to the real recognition. A refund is left out when its minus or brackets are clear, offered as uncertain when the mark could be a dash, and read as a payment when it has no sign. The list of purchased things is not read. Logging out deletes the pictures for good, and says so first.
- Widgets and shortcuts were run on a simulator only: the widgets on its Home Screen, the three shortcuts in the Shortcuts app in English. They were not spoken to Siri. The Lock Screen widget was drawn by a test and never put on a Lock Screen. On a phone, the folder shared with the widgets needs signing with a team. A widget shows a payment only after the app ran.

## The project

- There is no real server. A release build points at a placeholder HTTPS address. The local-network exception used in development is removed from release builds by a build step (checked in the plist of an unsigned Release simulator build, not in a signed archive).
- No TestFlight or App Store build, because there is no paid Apple Developer membership. [release.md](release.md) says what is missing.
- CI: on GitHub, lint, size limits, architecture rules and a secret scan run on pushes to `main` and `ci/**` and on pull requests. A build and test job for GitHub's `xcode-27` runners starts only by hand or on a `ci/**` branch. So a green badge on `main` says nothing about the tests. The Actions tab has the latest result of that job. It runs the package tests, the app unit tests, the journey and transfer UI tests, the documentation and an unsigned Release build. The other UI tests are only run on my Mac. CI does not check dependencies for known vulnerabilities and makes no software bill of materials. The mock API's workflow is written but has never run.
- MetricKit delivers only on a real phone, so no real report has been seen, only the conversion tested. The feature flags ship inside the app, so they cannot switch a feature off after release.
- System prompts, keyboards and alerts keep the device language when the in-app language is changed.
