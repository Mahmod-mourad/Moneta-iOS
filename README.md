# Moneta

A native iOS personal-finance app in the style of a European digital bank, built with Swift and SwiftUI.

**Status: work in progress.** This is a portfolio project. All data is mock data. There are no real bank connections or payments.

A full README with architecture, screenshots and setup instructions will be added as the app is built.

## Key decisions

- [001 Feature-first modularization](docs/adr/001-feature-first-modularization.md)
- [002 Dependency injection by hand](docs/adr/002-dependency-injection.md)
- [003 In-app language switch](docs/adr/003-in-app-language-switch.md)
- [004 Networking in its own package](docs/adr/004-networking-as-its-own-package.md)
- [005 Token refresh with an actor](docs/adr/005-token-refresh-with-an-actor.md)
- [006 Keychain storage choices](docs/adr/006-keychain-storage-choices.md)
- [007 App lock lives in Auth](docs/adr/007-app-lock-lives-in-auth.md)

## Known limitations

- All screens are placeholders with sample data. Buttons such as "Send money", "Cancel" and "Add transaction" do nothing yet.
- Tested on iOS 27 simulators only. The deployment target is iOS 26, which has not been run.
- Landscape is enabled but its layouts have not been checked.
- Keyboards, system alerts and share sheets keep the device language when the in-app language is changed.

