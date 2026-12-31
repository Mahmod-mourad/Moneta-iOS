# Architecture

Feature-first: one Swift package per feature, with five layers inside it (view, view model, use case, repository, store). Calls go one way. A feature never imports another feature (a script checks this). The app target only connects the packages.

```mermaid
flowchart TD
    App["Moneta app (composition root)"] --> Observability
    Observability --> Core
    App --> Sync --> Core
    Transactions & Budgets --> Sync
    Budgets --> NB & MN & Core & DS
    Insights --> NB & MN
    Receipts --> Sync & NB & MN & Core & DS
    Widgets["Widgets extension"] --> Glance --> Core & DS
    App --> Auth & Accounts & Transactions & Transfers & Settings & Insights & Budgets & Reports & Glance & Receipts & Privacy
    Reports --> Core & DS
    Auth & Accounts & Transactions & Transfers --> NB[NetworkingBridge]
    Auth & Accounts & Transactions & Transfers --> MN
    NB --> MN[MonetaNetworking]
    NB --> Core
    Auth & Accounts & Transactions & Transfers & Insights & Privacy --> Core
    Auth & Accounts & Transactions & Transfers & Settings & Insights & Privacy --> DS[DesignSystem]
    DS --> Core
```

Inside a feature package:

```text
Sources/<Feature>/
├── <Feature>.swift   the one public entry point
├── Presentation/     views and view models
├── Service/          use cases
├── Domain/           rules, as plain Swift
└── Data/             repositories, DTOs, SwiftData models
```

Reports has no `Data/` folder: it keeps nothing and reads through what the app hands it.

The app builds each feature once, in [`AppEnvironment`](../Moneta/App/AppEnvironment.swift) and
[`UserSession`](../Moneta/App/UserSession.swift), and hands features what they need from each other as closures. There is no
dependency-injection library ([ADR 002](adr/002-dependency-injection.md)). How data moves at run time is in
[system-design.md](system-design.md).

| Package | What it holds |
|---|---|
| `Packages/Core` | Money, IBAN (with a small Objective-C target), typed errors, Keychain wrapper, logger |
| `Packages/DesignSystem` | Tokens and components |
| `Packages/MonetaNetworking` | API client, retry, token store actor. No dependencies |
| `Packages/Observability` | Event counts, MetricKit reports and feature flags. Nothing is sent |
| `Packages/Sync` | Saved edits, the sync engine and its waiting times. Knows no feature |
| `Packages/NetworkingBridge` | Turns networking errors into app errors |
| `Packages/Features/Accounts` | Accounts and the total |
| `Packages/Features/Transactions` | Transaction list, search, filters, details |
| `Packages/Features/Transfers` | Transfer form, review, Face ID confirmation, sending, status |
| `Packages/Features/Auth` | Sign-in, session, app lock, deleting the account |
| `Packages/Features/Settings` | Language |
| `Packages/Features/Insights` | Spending questions, category suggestions, last month's figures, the AI switch, the bank's assistant |
| `Packages/Features/Budgets` | Budgets per category, alerts, quiet hours, links to a budget |
| `Packages/Features/Reports` | Reports for a week, month, quarter or year, their charts, and sharing them as PDF and CSV |
| `Packages/Features/Glance` | What widgets and Siri may show, the widget views, hiding balances |
| `Packages/Features/Receipts` | Reading a receipt, checking it, keeping it with its transaction |
| `Packages/Features/Privacy` | What is stored and sent, and the export as JSON and PDF |
