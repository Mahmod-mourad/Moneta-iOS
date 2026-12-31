# System design

Moneta is the phone half of a banking system. The bank in this project is a mock, so this page is about the app: what it
promises, how it keeps each promise, and what it expects from a server. None of it has met a real bank or a real iPhone.

**On this page:** [the promises](#what-the-app-has-to-get-right) · [the big picture](#the-big-picture) ·
[where data lives](#where-data-lives) · [the contract with the server](#what-the-app-asks-of-the-server) ·
[flows](#flows) · [failures](#when-things-go-wrong) · [what is not built](#what-a-real-bank-would-add)

## What the app has to get right

| Promise | How it is kept |
|---|---|
| A lost answer does not become a second payment | One key per confirmed transfer, saved before the request leaves. The app asks the bank by that key before it sends again. It relies on the server keeping the key, and does not cover a second phone or a log out while a transfer waits ([ADR 016](adr/016-unknown-outcome.md), [036](adr/036-a-sent-transfer-outlives-the-app.md)) |
| A transfer is not sent without the person | The sending code only takes a `ConfirmedTransfer`, which only the state machine can make, and only with a signature that Face ID has opened the key for ([ADR 014](adr/014-transfer-state-machine.md), [038](adr/038-the-phone-signs-the-exact-transfer.md)) |
| A signed-in person can look without a connection | Saved data shows first, and the server is asked after ([ADR 009](adr/009-cache-first-transaction-feed.md), [035](adr/035-open-before-the-server-answers.md)) |
| An edit made offline is not lost | It is saved as an operation before anything is sent. Notes, tags, categories and budgets carry a version and an id, so they are not applied twice. For receipts the last change wins ([ADR 026](adr/026-offline-edits-and-sync.md)) |
| A total with rows missing is not shown | Money is `Decimal`. A report or an answer with a row it could not read has no total. The on-device model never writes a number. A question can still be read wrongly, so the answer shows how it was read ([ADR 029](adr/029-what-a-report-counts.md), [020](adr/020-model-never-computes-money.md)) |
| One person never sees another's data | A folder per person, and the other folders are removed at sign-in |
| Little leaves the phone | Receipt pictures are read on the phone and stay there; the shop, total and day are synced. A question goes to the bank only when the person sends it ([ADR 039](adr/039-the-bank-assistant-is-asked-by-hand.md)). There is no analytics or crash service ([privacy](privacy.md)) |

## The big picture

```mermaid
flowchart TB
    bank["<b>Bank API</b><br/>a mock in this project"]
    subgraph phone["iPhone"]
        app["<b>Moneta app</b><br/>SwiftUI, 17 Swift packages"]
        widgets["Widget extension"]
        siri["Siri and Shortcuts"]
        onDevice["Face ID, Vision,<br/>Foundation Models"]
        keychain[("Keychain<br/>tokens, profile")]
        stores[("SwiftData and files<br/>a folder per person")]
        shared[("App Group file<br/>totals only")]
    end
    bank <-->|"HTTP(S)"| app
    app --> onDevice
    app <--> keychain
    app <--> stores
    app --> shared
    widgets --> shared
    siri --> shared
```

Only the app talks to the bank. A widget has no session: it reads one small file of totals that the app writes, and that
file has no numbers in it while balances are hidden or the app lock is on ([ADR 031](adr/031-what-widgets-may-show.md)).
A debug build talks plain HTTP to a server on the same computer; a release build accepts only HTTPS.

## Inside the app

```mermaid
flowchart LR
    root["App target<br/><i>builds everything</i>"] -.->|"passes dependencies and closures"| view
    subgraph feature["One feature package"]
        direction LR
        view["View"] --> vm["View model"] --> useCase["Use case"] --> repo["Repository"] --> store["SwiftData,<br/>Keychain, HTTP"]
    end
```

There are eleven feature packages and six shared ones, and no third-party package among them. A feature never imports
another feature. When Transfers needs the balances of Accounts, the app hands it a closure. A script in CI fails when a
layer or a feature reaches where it should not. The package graph is in [architecture.md](architecture.md).

## Where data lives

| Data | Where | Why there |
|---|---|---|
| Access and refresh tokens, the profile | Keychain, this device only | Not moved to another phone, and there before any file is opened |
| Accounts, transactions, budgets, what receipts say | SwiftData, one folder per person | So that the app opens without a connection |
| Edits the server does not have yet | SwiftData queue in the same folder | They survive a killed app |
| A transfer that has no answer yet | One small file, written before the request | So the question is still there after a restart |
| Totals for widgets and Siri | A file in the App Group | A widget runs in its own process |
| Pictures of receipts | JPEG files, encrypted while the phone is locked | They never leave the phone |

Protection classes, and when each of these is removed, are in [privacy.md](privacy.md).

## What the app asks of the server

| Request | For | What the server has to promise |
|---|---|---|
| `POST /auth/login`, `/auth/refresh`, `/auth/logout` | The session | A refresh token works once. Using it again ends the session |
| `GET /me`, `DELETE /me` | Profile, deleting the account | Deleting asks for the password again |
| `GET /accounts` | Balances | |
| `GET /accounts/{id}/transactions?cursor=&q=` | History, a page at a time, and search | Cursors stay valid while paging |
| `PATCH /transactions/{id}` | Note, tags, category | Checks `If-Match`, and remembers the ids of recent edits |
| `GET /changes?since=` | What changed on other devices | `410` when it no longer knows the cursor |
| `GET /budgets`, `PUT /budgets/{category}` | Budgets | The same version check |
| `GET /receipts`, `PUT` and `DELETE /receipts/{id}` | What a receipt says | There is no field for the picture |
| `POST /transfer-quotes` | The price before sending | A quote is good once, for five minutes |
| `POST /transfers` with `Idempotency-Key` | Sending money | Saves the key with the transfer, looks the key up before anything else, never handles two requests with one key at once, and the same key never moves money twice |
| `GET /transfers/{id}` | A transfer that is still processing | |
| `GET /transfers?idempotencyKey=` | Did it arrive? | Keys are kept for at least 24 hours |

## Flows

### Opening the app

```mermaid
sequenceDiagram
    participant A as App
    participant K as Keychain
    participant D as Saved data
    participant B as Bank

    A->>K: Is there a session and a profile?
    K-->>A: Yes
    A->>D: Read accounts and transactions
    D-->>A: Shown at once
    par While the screen is already usable
        A->>B: Profile and fresh data
    and
        A->>B: Sync: read changes, then send edits
    and
        A->>B: A transfer without an answer? Ask by key, send nothing
    end
    B-->>A: The answers replace what was saved
```

With the app lock on, nothing shows before Face ID, Touch ID or the passcode. If the server says the session has ended,
the app goes to sign-in and keeps the saved data for the same person.

### A transfer whose answer is lost

```mermaid
sequenceDiagram
    actor P as Person
    participant A as App
    participant F as File on the phone
    participant B as Bank

    P->>A: Confirm with Face ID
    A->>F: Save the transfer and its key
    A->>B: POST /transfers with the key
    B--xA: No answer
    A->>B: GET /transfers?idempotencyKey=
    alt The bank has it
        B-->>A: The transfer
        A-->>P: Its status
    else The bank never saw the key
        A->>B: POST again, with the same key
        B-->>A: The transfer
        A-->>P: Its status
    else The bank cannot be asked
        A-->>P: "We cannot confirm this transfer yet"
    end
```

The file is removed once there is an answer, or when the key is too old to prove anything. The second `POST` can be lost too; then the screen says that nobody knows
yet, and "Check status" goes through the same steps with the same key. If iOS closed the app in between, the next start
asks the bank by the key and never sends by itself. After 23 hours "never seen" proves nothing, because banks forget old
keys, so the app asks the person to look in their transactions first.

### The states of a transfer

```mermaid
stateDiagram-v2
    [*] --> draft
    draft --> awaitingAuth: reviewed
    awaitingAuth --> draft: edited
    awaitingAuth --> submitting: Face ID
    submitting --> awaitingAuth: not sent, or new price
    submitting --> draft: balance changed
    submitting --> outcomeUnknown: answer lost
    outcomeUnknown --> submitting: same key again
    draft --> outcomeUnknown: app restarted
    outcomeUnknown --> draft: too old to tell
    state answer <<choice>>
    submitting --> answer: accepted
    outcomeUnknown --> answer: bank had it
    answer --> pending: processing
    answer --> completed: done
    answer --> failed: declined
    submitting --> failed: refused
    pending --> completed: settled
    pending --> failed: declined
```

Not drawn: cancelling, going back to the form after a refusal, and starting a new transfer after one that is pending,
finished or failed. One function decides
every move, and a test runs 200 state and event pairs against a hand-written table of the 31 legal ones
([`TransferMachine`](../Packages/Features/Transfers/Sources/Transfers/Domain/TransferMachine.swift),
[tests](../Packages/Features/Transfers/Tests/TransfersTests/TransferMachineTests.swift)).

### Ten requests, one new token

```mermaid
sequenceDiagram
    participant R as Ten requests
    participant T as TokenStore actor
    participant B as Bank

    R->>B: Sent with the old access token
    B-->>R: 401, ten times
    R->>T: Each asks for a newer token
    Note over T: The first starts one refresh.<br/>The other nine wait for it.
    T->>B: POST /auth/refresh
    B-->>T: New tokens
    T-->>R: The same new token for all ten
    R->>B: Each request once more
```

The refresh runs in a task of its own, so one caller that is cancelled does not cancel it for the others. A refusal from
the server ends the session. A network failure does not. One rare case does: the server renews the token, the answer is
lost, and the next try uses the old one ([ADR 005](adr/005-token-refresh-with-an-actor.md)).

### An edit made offline

```mermaid
flowchart TD
    edit["A note, tag or category is changed"] --> queue["Saved as an operation"]
    queue --> read["A sync run: first read what changed elsewhere"]
    read --> merge{"Merge three copies,<br/>field by field"}
    merge -->|"already there"| done["Removed from the queue"]
    merge -->|"something to send"| patch["PATCH with the version and the edit id"]
    merge -->|"the same note was<br/>changed on both sides"| person["The person chooses"]
    patch -->|"saved"| done
    patch -->|"409: a newer version"| read
    person --> queue
```

A run starts after an edit, when the app is opened and when the network comes back. iOS may also grant background time,
which works only while the app is still in memory and has not been seen running. After
a failed run it waits 2 seconds, then twice as long each time, up to 5 minutes. Budgets and receipts use the same engine,
which knows nothing about any of the three ([`SyncEngine`](../Packages/Sync/Sources/Sync/SyncEngine.swift),
[ADR 026](adr/026-offline-edits-and-sync.md)).

### A question about spending

```mermaid
flowchart LR
    question["A question in English,<br/>Arabic or German"] --> rules{"Do fixed rules<br/>understand it all?"}
    rules -->|yes| sum["Code loads the rows<br/>and adds them up"]
    rules -->|"Not Arabic, only everyday<br/>words unknown"| model["On-device model<br/>names categories"]
    rules -->|no| refuse["I did not<br/>understand"]
    model -->|"one category per word"| sum
    model -->|"anything else,<br/>too slow, or off"| refuse
    sum -->|all rows loaded| answer["The figure, how the question<br/>was read, and the rows"]
    sum -->|some rows missing| noFigure["No figure"]
```

The model can only answer with category names. It cannot produce an amount
([ADR 018](adr/018-on-device-model-and-arabic.md), [020](adr/020-model-never-computes-money.md)).

## When things go wrong

| What happens | What the person gets | Where it is tested |
|---|---|---|
| The answer to a transfer is lost | A lookup by key, one resend, or "we cannot confirm yet" | `SubmitTransferUseCaseTests` |
| The app is closed while the bank is silent | The same question at the next start | `SentTransferTests`, `TransferRestartUITests` |
| Many requests hold an expired token | One refresh | `TokenStoreConcurrencyTests` |
| No connection at the start | Saved data, and edits wait in the queue | `SavedStartTests`, `SyncEngineTests` |
| A note was changed both here and on another device | A choice between the two texts | `AnnotationEditTests`, `UnseenChangeTests` |
| Part of the history cannot be read | No total, instead of a wrong one | `ReportBuilderTests` |
| The on-device model is missing, slow or off | The rules answer, and the screen says when they could not | `ModelFallbackTests` |

More claims, each with its test, are in [claims.md](claims.md).

## Speed and memory

Measured on a simulator, so good for comparing two versions of the code and poor for saying how a phone feels:

- A question about 5,000 transactions went from 3.69 s to 0.66 s after the history stopped being read again for every page
  (a fake bank, so no network time).
- A list of 10,000 rows peaks at 78 MB in a UIKit list and 85 MB in a SwiftUI `List`.

How each was measured is in [performance.md](performance.md).

## What a real bank would add

None of this is built.

- A server that refuses a transfer without a signature. The app signs every one ([ADR 038](adr/038-the-phone-signs-the-exact-transfer.md)), the backend checks a signature when it is there, and the mock ignores it.
- Certificate pinning.
- Alerts pushed by the server. Today the phone works them out, and remote push needs a paid Apple account.
- Reading only what changed in the history. Today `/changes` covers notes, tags and categories, and a narrow filter can
  download the whole history.
- A server that keeps idempotency keys and an audit trail on disk. The mock keeps its data in memory.
