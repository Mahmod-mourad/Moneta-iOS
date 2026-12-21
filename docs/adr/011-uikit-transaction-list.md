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

Memory is the real gain (about a fifth less). The CPU time difference is inside the run-to-run noise. Frame hitches were not measured: that needs a real device.

## Alternatives considered
- **SwiftUI `List` only.** Simpler, and scrolled without a visible problem in the simulator (no hitch data). Rejected for the memory difference and to show the bridge.

## Consequences
- Easier: control over recycling and updates.
- Harder: two list implementations to keep alike; the environment (locale, layout direction) has to be passed into each cell by hand.
