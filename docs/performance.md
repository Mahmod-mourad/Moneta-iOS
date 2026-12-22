# Performance and memory

All numbers come from the iPhone 18 Pro simulator, iOS 27.2, Debug build, on one Mac. Nothing here was
measured on a device. Simulator numbers are good for comparing two versions of the same code and poor for
saying how the app feels on a phone.

## What was measured

### Scrolling 10,000 rows (module 3)

`ScrollPerformanceUITests`: 10,000 generated rows already loaded, four fast swipes, five iterations each.
Frame hitches were not measured.

| Metric | UIKit list | SwiftUI `List` |
|---|---|---|
| Peak memory | 97 MB | 124 MB |
| CPU time | 3.52 s | 3.61 s |

The raw results are not stored in the repository: run `ScrollPerformanceUITests` to produce them again.
Memory is the difference, about a fifth less. The CPU gap is inside run-to-run noise. This is why the long
list is UIKit ([ADR 011](adr/011-uikit-transaction-list.md)).

### Leaks during a full journey (module 5)

`bash scripts/leaks-sample.sh` runs the English journey UI test (sign in, accounts, search, transfer,
updated balance) and runs the `leaks` tool on the app process while it goes. Run on 2026-12-22:

| Sample | Root leaks | Leaked blocks | Bytes |
|---|---|---|---|
| 2 | 20 | 47 | 1,504 |
| 3 | 22 | 52 | 1,664 |
| 4 | 22 | 53 | 1,696 |

(Sample 1 caught the app before it was ready.) Two earlier single runs gave 48 blocks and 1,536 bytes.

Then the same run with malloc stack logging (`bash scripts/leaks-sample.sh stacks`), so each block has a call
stack. Sample 3 of that run: 56 blocks, 2,624 bytes. Every root leak has a stack, and none of them has a Moneta
frame at the point where the memory was taken:

| Blocks | Taken by | What it is |
|---|---|---|
| about 50 | `NSBundle loadAndReturnError` called from `AXCodeItem loadWithStrategy` (UIAccessibility) | The system loading accessibility bundles into the app. It happens because XCUITest turns accessibility on. It grows with the screens visited, which is why the count rose during the journey. It does not happen in a normal run. |
| 2 (80 bytes) | `NSSQLStoreMappingGenerator defaultMappingGenerator`, under SwiftData opening the transaction store | A Core Data singleton made once when the store opens. It does not grow. |
| a few | system allocation with no frames from us | Not attributed any further. |

So: nothing found that our code leaks, in this journey, in a debug build, with the tool I have. That is a narrower
claim than "the app has no leaks". Code paths the journey does not visit were not sampled.

The retain-cycle risk that matters most is the long-lived `for await` loops that watch the network or the session.
Three tests (`AccountsLifetimeTests`, `TransactionsLifetimeTests`, `SessionLifetimeTests`) cancel the watcher and
check that the feed is released and the view model is freed. Each fails if a retain cycle is added (checked by
adding one to each).

### Launch time (module 5b)

`LaunchPerformanceUITests.testLaunchTime` (`TEST_RUNNER_MEASURE_PERF=1`): `XCTApplicationLaunchMetric`, 10 launches
of the debug build to the sign-in screen. Average **3.12 s**, relative standard deviation 9.6%, range about 3.0 to
3.8 s. A debug build with a separate debug dylib on a simulator is much slower than a release build on a phone, so
this is a baseline to compare against, not a statement about how the app feels. It has not been compared with
anything. No change was made because of it.

## What was not done

- No Time Profiler or Allocations trace of the app doing real work. `xctrace record --launch` works on the
  simulator and I recorded one, but of an idle launch to the sign-in screen, which says nothing useful.
  `xctrace record --attach` to the running app failed ("Cannot find process") for the simulator, so the traces
  could not be taken while the UI test drove the app. A person can do it in Instruments by hand.
- No before and after: nothing was changed because of a profile or a measurement.
- No frame-hitch numbers. `XCTHitchMetric` ran on the long list but the result bundle holds no metric values on
  the simulator, so there is nothing to report.
- No device.
