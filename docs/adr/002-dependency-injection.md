# 002 — Wire dependencies by hand in one composition root

Date: 2026-12-21
Status: Accepted

## Context
View models need use cases, use cases need repositories, and tests need to replace the real storage. The app also has to start with an isolated store during UI tests so they never touch the language saved on the device. Something has to decide who builds what.

## Decision
- `AppEnvironment` in the app target is the only place that creates objects and passes them down through initializers.
- Each feature exposes one facade (for example `SettingsModule`) whose initializer takes what it needs from outside (`UserDefaults` for Settings) and builds its own use cases and view model internally.
- Where a view needs shared state it receives it as a parameter; the only SwiftUI environment values used are locale and layout direction.
- Tests build the same objects with fakes through the same initializers. A launch argument (`-uiTesting`) switches `AppEnvironment` to an isolated store.

## Alternatives considered
- **A DI framework (Factory, Swinject, Needle).** Rejected: a dependency and a macro or runtime registry for a graph that fits in one file. It would hide the wiring that is currently easy to read.
- **A global singleton or `shared` instances.** Rejected: tests cannot isolate state, and dependencies become invisible in the signature.
- **SwiftUI `@Environment` for every service.** Rejected: a missing value fails at runtime, not at compile time, and it spreads the wiring across views.

## Consequences
- Easier: the whole object graph is readable in one file; missing dependencies are compile errors.
- Harder: `AppEnvironment` grows with every feature and passing values through several initializers is repetitive. Revisit when it passes about 150 lines or when three levels of passing appear.
- Not resolved: lifetimes of objects that must outlive a screen (network client, database) are decided when they appear in module 2 and 3.

## Interview answer (60 seconds)
I use plain constructor injection with one composition root. For an app this size a framework adds more magic than it removes. I accepted the repetition of passing arguments, because every dependency is visible in a signature and a missing one fails the build.
