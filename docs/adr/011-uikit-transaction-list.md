# 011 — The long transaction list is a UIKit collection view

Date: 2026-12-21
Status: Accepted

## Context
The list can hold more than 10,000 rows. The project also needs one honest place where UIKit is bridged into SwiftUI.

## Decision
A `UICollectionView` with a list layout and a diffable data source, wrapped in `UIViewRepresentable`. Cells reuse the SwiftUI row through `UIHostingConfiguration`. The SwiftUI `List` stays as a debug-only baseline behind `-swiftUIList`.

## Measurement
`ScrollPerformanceUITests`: 10,000 rows, four fast swipes, 5 iterations each. iPhone 18 Pro **simulator**, iOS 27.2, **Debug** build.

| Metric | UIKit | SwiftUI `List` |
|---|---|---|
| Peak memory | 97 MB | 124 MB |
| CPU time | 3.52 s | 3.61 s |
| CPU instructions | 22.9 G | 25.0 G |

In this run memory was the gain (about a fifth less). The CPU time difference is inside the run-to-run noise. Frame hitches were not measured: that needs a real device.

## Alternatives considered
- **SwiftUI `List` only.** Simpler, and scrolled without a visible problem in the simulator (no hitch data). Rejected for the memory difference and to show the bridge.

## Consequences
- Easier: control over recycling and updates.
- Harder: two list implementations to keep alike; the environment (locale, layout direction) has to be passed into each cell by hand.

## Update, 2026-12-24: measured again, and the gap is smaller
The same test on the current app (Xcode 27.3) gave 78 MB against 85 MB at peak (about 8% less, with 7% and 3% deviation between
iterations) and 3.81 s against 3.90 s of CPU time. The old gap did not repeat, and I do not know whether the app or Xcode made
the difference. Memory is therefore a weak reason for UIKit here. The list stays, because it works and is tested, and because
replacing it would cost more than it saves. Starting today, I would begin with SwiftUI's `List`.
