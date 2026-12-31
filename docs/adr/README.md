# Decisions

One page per decision: what was chosen, what was rejected and what it costs. When a decision turned out wrong or was changed later, the
page says so at its end. Number 021 was kept for sending questions to a server and was never needed.

**If you read five:** [005](005-token-refresh-with-an-actor.md), [014](014-transfer-state-machine.md), [016](016-unknown-outcome.md),
[018](018-on-device-model-and-arabic.md) and [026](026-offline-edits-and-sync.md).

## Structure

| | Decision |
|---|---|
| [001](001-feature-first-modularization.md) | One local package per feature, with five layers inside it |
| [002](002-dependency-injection.md) | Dependencies are passed by hand, from one place |
| [004](004-networking-as-its-own-package.md) | The HTTP client is a package of its own without dependencies |
| [013](013-networking-bridge-and-session-client.md) | One client for the session, and one place that turns its errors into the app's |
| [003](003-in-app-language-switch.md) | The language can be changed inside the app |
| [017](017-component-snapshots-with-imagerenderer.md) | Pictures of the components are compared without a library |
| [024](024-observability-on-the-device.md) | Counts and health reports stay on the phone |
| [037](037-home-leads-with-the-money.md) | Home leads with the money, and red means danger |

## Session and privacy

| | Decision |
|---|---|
| [005](005-token-refresh-with-an-actor.md) | An actor makes sure that many failing requests cause one token refresh |
| [006](006-keychain-storage-choices.md) | The session is one Keychain item that never leaves the phone |
| [007](007-app-lock-lives-in-auth.md) | The app lock: when it closes, how time is measured, what it protects |
| [025](025-export-and-delete-in-the-app.md) | Export of the data, and deleting the account |
| [035](035-open-before-the-server-answers.md) | The app opens with saved data and asks the server afterwards |

## Money

| | Decision |
|---|---|
| [008](008-money-conversion-and-demo-rates.md) | Amounts are `Decimal`, and a sum is rounded once |
| [012](012-objective-c-iban-validator.md) | The IBAN checksum is written in Objective-C |
| [014](014-transfer-state-machine.md) | A transfer is a state machine, and the compiler asks for the confirmation |
| [015](015-idempotency-and-quotes.md) | One key for each confirmed price |
| [016](016-unknown-outcome.md) | What the app does when the answer to a transfer is lost |
| [036](036-a-sent-transfer-outlives-the-app.md) | A sent transfer is saved until the bank has answered |
| [038](038-the-phone-signs-the-exact-transfer.md) | A key in the Secure Enclave signs the exact transfer |

## Transactions, sync and budgets

| | Decision |
|---|---|
| [009](009-cache-first-transaction-feed.md) | Saved rows show first, then the server's |
| [010](010-search-cancellation-with-tasks.md) | Search waits with Combine and cancels with tasks |
| [011](011-uikit-transaction-list.md) | The long list is a UIKit collection view |
| [026](026-offline-edits-and-sync.md) | Notes, tags and categories are edited offline and merged field by field. Replaces [019](019-category-override.md) |
| [027](027-budget-alerts-on-the-phone.md) | Budget alerts are worked out on the phone |
| [028](028-notification-permission-and-push.md) | When to ask for notifications |
| [029](029-what-a-report-counts.md) | What a report counts, and when it shows no number |
| [030](030-report-pdf-and-table.md) | A report as a PDF and as a table |

## On-device intelligence

| | Decision |
|---|---|
| [018](018-on-device-model-and-arabic.md) | Fixed rules read a question first, and the model may only name a category |
| [020](020-model-never-computes-money.md) | The model never computes or moves money |
| [022](022-category-suggestion.md) | A suggested category changes nothing until it is accepted |
| [023](023-monthly-summary-without-a-model.md) | Last month's figures are written by code |
| [039](039-the-bank-assistant-is-asked-by-hand.md) | The bank's assistant gets a question only when the person sends it |
| [040](040-the-phone-begins-the-trace.md) | One id from a tap to the servers |

## Outside the app, and receipts

| | Decision |
|---|---|
| [031](031-what-widgets-may-show.md) | What may leave the app into widgets |
| [032](032-app-intents.md) | Siri, Spotlight and Shortcuts |
| [033](033-reading-receipts-on-the-phone.md) | Receipts are read on the phone, and the person decides |
| [034](034-receipt-sync-without-pictures.md) | What a receipt says is synced, its picture is not |
