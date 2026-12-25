# 001 — Split the app into local Swift Packages, one per feature

Date: 2026-12-21
Status: Accepted

## Context
Moneta will grow to about ten features (accounts, transfers, budgets, reports and so on). One app target with folders by layer (`Views/`, `Models/`, `Services/`) lets any file import any other, so a change to transfers can break budgets and nothing stops it. Build times also grow with every feature, because the whole target recompiles.

## Decision
- `Packages/Core`: logging, typed errors, `Money`, date formatting. No business meaning, depends on no one.
- `Packages/DesignSystem`: colour, type, spacing tokens and components. Depends on `Core` only.
- `Packages/Features/<Feature>`: one package per feature with one `.library` product, one facade (the entry point; apart from it only the plain values that go in and out are `public`) and four folders inside: `Presentation/`, `Service/`, `Domain/`, `Data/`.
- The app target is the composition root only: it builds the features and wires navigation.
- Rules enforced, not just written: `check-architecture.sh`, which runs in CI and by hand, fails when `Domain/` or `Service/` imports SwiftUI, SwiftData or WidgetKit, when `Core` or `DesignSystem` mention a feature, or when a feature has more than one library product. The package graph itself forbids cycles.
- Features talk to each other only through the other feature's facade.

## Alternatives considered
- **Layer-first folders in one target** (`Views/`, `ViewModels/`, `Repositories/`). Rejected: nothing enforces boundaries, features end up entangled, and it does not scale past a few screens.
- **One package per layer** (`UI`, `Domain`, `Data` shared by all features). Rejected: every feature change touches every package, and the packages grow into the same tangle with a thinner wall around it.
- **Tuist or a full modular framework.** Rejected: more tooling to learn and maintain than a single-developer project needs. XcodeGen plus local packages gives the same boundaries.

## Consequences
- Easier: each feature builds and tests alone; the dependency direction is checked by the compiler and by the script.
- Harder: more `Package.swift` files, and `public` has to be written deliberately. A new feature costs about ten minutes of wiring.
- UI-only packages cannot run with `swift test` on the Mac; they are tested with `xcodebuild` on the simulator. `Core` runs on both.
- Not resolved: where cross-cutting Sync lives. Decided in an ADR in module 6.

## Interview answer (60 seconds)
I split the app into local Swift Packages by feature, with Core and a Design System underneath. The point is that boundaries are enforced by the compiler and a check script instead of by discipline. The cost is more manifests and some friction around `public`, and I accepted that because a bad dependency becomes a build error on the day it is written.
