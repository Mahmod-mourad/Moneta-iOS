# Screenshots

The eight pictures in the README are named `readme-*`, show the data of the scheme "Moneta Demo" and are taken by `ReadmePicturesUITests`. Most others come from UI tests against a built-in stand-in server, so rows such as "Shop 1" are generated. Those named `07-live-*` come from the real mock API, and `09-draw-*` are drawn by a unit test. The sample-state buttons at the bottom of Settings (in older pictures: of Home) are only in debug builds. `02-home` shows sample accounts from before there was a server for them. The offline shots use a stand-in connectivity signal, so they show how the screens react to it, not the system network monitor.

The page became slightly darker and the cards lost their outline when Home was redesigned ([ADR 037](adr/037-home-leads-with-the-money.md)). Only the pictures of Home, of the unknown transfer and those in the README were taken again.

Some pictures are older still and may miss newer buttons: all `02-*`, `11-*-de`, `11-app-switcher-sheet`, `12-details-large`, `12-settings-*`, `12-summary-*` and `12-suggestion-{ar,dark,large}`.

File names in `docs/screenshots/` start with the module and the screen. Some also have the language or the scheme.

| Home | Transactions | Details |
|---|---|---|
| ![Home](screenshots/03-home-en-light.png) | ![Transactions](screenshots/03-transactions-en-light.png) | ![Details](screenshots/03-transaction-detail-en-light.png) |

| Filters | No match | Home (Arabic) |
|---|---|---|
| ![Filters](screenshots/03-filter-sheet-en-light.png) | ![No match](screenshots/03-filter-none-en-light.png) | ![Home in Arabic](screenshots/03-home-ar.png) |

| Loading | Empty | First load failed |
|---|---|---|
| ![Loading](screenshots/03-transactions-loading-en-light.png) | ![Empty](screenshots/03-home-empty-en-light.png) | ![Error](screenshots/03-home-error-en-light.png) |

| Offline, Transactions | Offline, Home | Server unreachable |
|---|---|---|
| ![Offline](screenshots/03-transactions-offline-en-light.png) | ![Offline Home](screenshots/03-home-offline-en-light.png) | ![Unreachable](screenshots/03-transactions-unreachable-en-light.png) |

| Review | Processing | Completed |
|---|---|---|
| ![Review](screenshots/04-review-en-light.png) | ![Pending](screenshots/04-pending-en-light.png) | ![Completed](screenshots/04-completed-en-light.png) |

| Price changed | Declined | Outcome unknown |
|---|---|---|
| ![Conflict](screenshots/04-conflict-en-light.png) | ![Declined](screenshots/04-declined-en-light.png) | ![Unknown](screenshots/04-unknown-en-light.png) |

| Form | Sending | Review (Arabic) |
|---|---|---|
| ![Form](screenshots/04-form-en-light.png) | ![Sending](screenshots/04-sending-en-light.png) | ![Review in Arabic](screenshots/04-review-ar.png) |

| Result (Arabic) | Processing (Arabic) | Price changed (Arabic) |
|---|---|---|
| ![Result in Arabic](screenshots/04-result-ar.png) | ![Pending in Arabic](screenshots/04-pending-ar.png) | ![Conflict in Arabic](screenshots/04-conflict-ar.png) |

| Sign in | Home | Session ended |
|---|---|---|
| ![Wrong password](screenshots/02-wrong-password.png) | ![Home](screenshots/02-home.png) | ![Session ended](screenshots/02-session-ended.png) |

| Refresh failed | App lock | Settings (Arabic) |
|---|---|---|
| ![Refresh failed](screenshots/02-refresh-failed.png) | ![Locked](screenshots/02-locked.png) | ![Settings in Arabic](screenshots/02-settings-ar.png) |

| Signing in | Restoring a session | Sign-in (Arabic, dark) |
|---|---|---|
| ![Signing in](screenshots/02-signing-in.png) | ![Checking the session](screenshots/02-restoring.png) | ![Sign-in in Arabic, dark](screenshots/02-signin-ar-dark.png) |

| Invalid email | Log out confirmation |
|---|---|
| ![Invalid email](screenshots/02-invalid-email.png) | ![Log out confirmation](screenshots/02-logout-confirmation.png) |

The failing states of the app lock and Log out are in `docs/screenshots/` too (`02-lock-*`, `02-locked-*`, `02-logout-failed.png`).

## Ask Moneta and category suggestions (after v1.0.0)

| Answer | Answer (Arabic) | Suggestion |
|---|---|---|
| ![Answer](screenshots/12-ask-en.png) | ![Answer in Arabic](screenshots/12-ask-ar.png) | ![Suggestion](screenshots/12-suggestion.png) |

| Model turned off | Why there is no answer | Last month (dark) |
|---|---|---|
| ![Model turned off](screenshots/12-ai-off-settings.png) | ![Reason](screenshots/12-ai-off-ask.png) | ![Last month, dark](screenshots/12-summary-dark.png) |

| Last month (Arabic) | Suggestion (Arabic) | Suggestion (largest text) |
|---|---|---|
| ![Last month in Arabic](screenshots/12-summary-ar.png) | ![Suggestion in Arabic](screenshots/12-suggestion-ar.png) | ![Suggestion, largest text](screenshots/12-suggestion-large.png) |

The states below use a stand-in model in a debug build, because a test cannot choose the state of Apple's model.

| Read by the model | Suggested by the model | Not saved |
|---|---|---|
| ![Answer with the AI label](screenshots/12-state-ai-answer.png) | ![Suggestion with the AI label](screenshots/12-state-ai-suggestion.png) | ![Not saved](screenshots/12-state-not-saved.png) |

| Device cannot run the model | Apple Intelligence off | Model not ready |
|---|---|---|
| ![Not eligible](screenshots/12-state-deviceNotEligible.png) | ![Apple Intelligence off](screenshots/12-state-turnedOff.png) | ![Not ready](screenshots/12-state-notReady.png) |

| Language not supported | Took too long | Nothing found |
|---|---|---|
| ![Language](screenshots/12-state-language.png) | ![Too long](screenshots/12-state-too-long.png) | ![Nothing found](screenshots/12-state-nothing.png) |

| History incomplete | Saved rows only | Loading failed |
|---|---|---|
| ![Incomplete](screenshots/12-state-incomplete.png) | ![Saved rows](screenshots/12-state-saved.png) | ![Failed](screenshots/12-state-failed.png) |

## Notes and sync (after v1.0.0)

| Waiting to be sent | In the list | Changed in two places |
|---|---|---|
| ![Waiting](screenshots/06-note-waiting.png) | ![List](screenshots/06-list-waiting.png) | ![Conflict](screenshots/06-conflict.png) |

| Refused by the server | Editor | Decision needed |
|---|---|---|
| ![Refused](screenshots/06-refused.png) | ![Editor](screenshots/06-editor.png) | ![Decision](screenshots/06-list-decision.png) |

| Sent | Changes from other devices not loaded |
|---|---|
| ![Sent](screenshots/06-note-sent.png) | ![Not loaded](screenshots/06-list-not-updated.png) |

| Arabic | German | Editor, largest text |
|---|---|---|
| ![Arabic](screenshots/06-conflict-ar.png) | ![German](screenshots/06-conflict-de.png) | ![Largest text](screenshots/06-editor-large.png) |

| The other version changed again | Arabic | German | Largest text |
|---|---|---|---|
| ![Changed again](screenshots/06-changed-again-en.png) | ![Arabic](screenshots/06-changed-again-ar.png) | ![German](screenshots/06-changed-again-de.png) | ![Largest text](screenshots/06-changed-again-large.png) |

## Budgets (after v1.0.0)

| No budgets yet | Budgets | One budget |
|---|---|---|
| ![Empty](screenshots/07-empty.png) | ![Budgets](screenshots/07-list.png) | ![One budget](screenshots/07-detail.png) |

| Editor | Alerts offered | Notifications not allowed |
|---|---|---|
| ![Editor](screenshots/07-editor.png) | ![Offer](screenshots/07-live-offer.png) | ![Denied](screenshots/07-denied.png) |

| Notification | Alert choices | Refused by the server |
|---|---|---|
| ![Notification](screenshots/07-live-notification.png) | ![Choices](screenshots/07-alert-settings.png) | ![Refused](screenshots/07-refused.png) |

| Without a connection | Arabic | German |
|---|---|---|
| ![Waiting](screenshots/07-waiting.png) | ![Arabic](screenshots/07-list-ar.png) | ![German](screenshots/07-list-de.png) |

| Before it is removed (German) | No such budget (German) | Dark mode |
|---|---|---|
| ![Question](screenshots/07-remove-de.png) | ![No such budget](screenshots/07-none-de.png) | ![Dark mode](screenshots/07-list-dark.png) |

| A transaction cannot be read | The bank cannot be reached | Never loaded |
|---|---|---|
| ![Incomplete](screenshots/07-incomplete.png) | ![Saved numbers](screenshots/07-stale.png) | ![Error](screenshots/07-down.png) |

| Largest text | Editor (Arabic) | Its transactions |
|---|---|---|
| ![Largest text](screenshots/07-detail-large.png) | ![Editor in Arabic](screenshots/07-editor-ar.png) | ![Transactions](screenshots/07-transactions.png) |

## Privacy and German (after v1.0.0)

| Privacy | Privacy (Arabic) | Privacy (German) |
|---|---|---|
| ![Privacy](screenshots/11-privacy-en.png) | ![Privacy in Arabic](screenshots/11-privacy-ar.png) | ![Privacy in German](screenshots/11-privacy-de.png) |

| Delete account | Delete account (Arabic) | Delete account (German) |
|---|---|---|
| ![Delete account](screenshots/11-delete-en.png) | ![Delete account in Arabic](screenshots/11-delete-ar.png) | ![Delete account in German](screenshots/11-delete-de.png) |

| Export ready | Wrong password | After deleting |
|---|---|---|
| ![Export ready](screenshots/11-privacy-ready-en.png) | ![Wrong password](screenshots/11-delete-wrong-en.png) | ![Clean sign-in](screenshots/11-delete-done-en.png) |

| Home (German) | Transactions (German) | Settings (German) |
|---|---|---|
| ![Home in German](screenshots/11-home-de.png) | ![Transactions in German](screenshots/11-transactions-de.png) | ![Settings in German](screenshots/11-settings-de.png) |

| Review (German) | Review (German, largest text) | An open sheet in the app switcher |
|---|---|---|
| ![Review in German](screenshots/11-review-de.png) | ![Review in German, largest text](screenshots/11-review-large-de.png) | ![Covered sheet](screenshots/11-app-switcher-sheet.png) |

| Export failed | Export with something missing | Export from saved rows |
|---|---|---|
| ![Failed](screenshots/11-export-failed-en.png) | ![Incomplete](screenshots/11-export-incomplete-en.png) | ![Saved rows](screenshots/11-export-stale-en.png) |

| Deletion waits for a transfer | Deletion not confirmed |
|---|---|
| ![Pending transfer](screenshots/11-delete-pending-en.png) | ![Not confirmed](screenshots/11-delete-unconfirmed-en.png) |

## Reports (after v1.0.0)

| This month | Day by day and shops | A category is chosen |
|---|---|---|
| ![Month](screenshots/08-month.png) | ![Trend](screenshots/08-month-2.png) | ![Chosen](screenshots/08-chosen.png) |

| Preview of the PDF | Nothing in the period | A row is missing |
|---|---|---|
| ![Preview](screenshots/08-preview.png) | ![Empty](screenshots/08-empty.png) | ![Incomplete](screenshots/08-incomplete.png) |

| Arabic | Dark | German |
|---|---|---|
| ![Arabic](screenshots/08-ar.png) | ![Dark](screenshots/08-dark.png) | ![German](screenshots/08-de.png) |

| Largest text | PDF preview in Arabic | Sideways |
|---|---|---|
| ![Largest text](screenshots/08-large.png) | ![Arabic PDF](screenshots/08-preview-ar.png) | ![Sideways](screenshots/08-landscape.png) |

## Widgets and Shortcuts (after v1.0.0)

The first three rows are the simulator's Home Screen, the app and Apple's Shortcuts app. The others are drawn by a test from the same views.

| On the Home Screen | Balances hidden | Home with balances hidden | The setting |
|---|---|---|---|
| ![Widgets](screenshots/09-home.png) | ![Hidden](screenshots/09-widgets-hidden.png) | ![Home](screenshots/09-home-hidden.png) | ![Setting](screenshots/09-setting.png) |

| Transactions with balances hidden | Budgets | Reports and Ask Moneta | A transfer still shows what is confirmed |
|---|---|---|---|
| ![Transactions](screenshots/09-hidden-transactions.png) | ![Budgets](screenshots/09-hidden-budgets.png) | ![Reports](screenshots/09-hidden-reports.png) | ![Review](screenshots/09-hidden-review.png) |

| In the widget gallery | In the Shortcuts app | "Show my balance" | "Note on my last transaction" |
|---|---|---|---|
| ![Gallery](screenshots/09-gallery.png) | ![Shortcuts](screenshots/09-shortcuts.png) | ![Answer](screenshots/09-shortcuts-balance.png) | ![Editor](screenshots/09-shortcuts-note.png) |

| Budgets | Arabic | German | Older than a day | Largest text |
|---|---|---|---|---|
| ![Budgets](screenshots/09-draw-medium.png) | ![Arabic](screenshots/09-draw-medium-ar.png) | ![German](screenshots/09-draw-medium-de.png) | ![Old](screenshots/09-draw-medium-old.png) | ![Largest text](screenshots/09-draw-medium-largest.png) |

| Small | Small, largest text |
|---|---|
| ![Small](screenshots/09-draw-small.png) | ![Small, largest text](screenshots/09-draw-small-largest.png) |

| Lock Screen: left of the fullest budget | More than a day old | Balances hidden |
|---|---|---|
| ![Ring](screenshots/09-draw-ring.png) | ![Old](screenshots/09-draw-ring-old.png) | ![Hidden](screenshots/09-draw-ring-hidden.png) |

## Receipts (after v1.0.0)

The receipts are pictures that `scripts/make-sample-receipts.swift` draws. The recognition is real.

| No receipts yet | Scan or choose | What was read, and where | Every value can be changed |
|---|---|---|---|
| ![Empty](screenshots/10-empty.png) | ![Choose](screenshots/10-choose.png) | ![Review](screenshots/10-review.png) | ![Review, further down](screenshots/10-review-2.png) |

| Transactions that fit | From a transaction with another amount | Full screen | The list |
|---|---|---|---|
| ![Matches](screenshots/10-match.png) | ![Other amount](screenshots/10-from-transaction.png) | ![Zoom](screenshots/10-zoom.png) | ![List](screenshots/10-list.png) |

| A kept receipt | Under its transaction | From another phone, without its picture |
|---|---|---|
| ![Receipt](screenshots/10-receipt.png) | ![Transaction](screenshots/10-transaction.png) | ![No picture](screenshots/10-elsewhere.png) |

| Not a picture | Not a receipt | A wrong total | The camera is not allowed |
|---|---|---|---|
| ![Unreadable](screenshots/10-unreadable.png) | ![Not a receipt](screenshots/10-not-a-receipt.png) | ![Wrong total](screenshots/10-wrong-total.png) | ![Denied](screenshots/10-camera-denied.png) |

| Before a scan is thrown away | Full screen with the frames |
|---|---|
| ![Discard](screenshots/10-discard.png) | ![Frames](screenshots/10-zoom-frames.png) |

| Arabic | German | Dark mode | Largest text |
|---|---|---|---|
| ![Arabic](screenshots/10-ar.png) | ![German](screenshots/10-de.png) | ![Dark mode](screenshots/10-dark.png) | ![Largest text](screenshots/10-large.png) |
