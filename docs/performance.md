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

What this does and does not say:

- The leaks are small: about 1.7 KB in 32-byte blocks, in short chains. No block names a Moneta type or a Swift
  type, because the app was not run with malloc stack logging. **I could not tell whether they come from our code
  or from system frameworks.** I did not claim "no leaks".
- The count grew by about six blocks over the journey. That is not a growing leak of the kind that matters (a
  screen kept alive on every visit), but it was not investigated further.
- The retain-cycle risk that matters most is the long-lived `for await` loops that watch the network. A test
  (`AccountsLifetimeTests`) cancels the watcher and checks that the feed is released and the view model is
  freed. It fails if a retain cycle is added (checked by adding one). Only the Accounts home has this test.
  The same loop in `TransactionsViewModel` and the session loop in `SessionViewModel` do not, yet.

## What was not done

- Instruments' Time Profiler, Allocations and SwiftUI templates were not run. `xctrace` can record the first
  two from the command line, but the traces need a person to read them, and no profiling session was done.
- No before and after: nothing was changed because of a profile. The only fixes in this module came from the
  snapshot tests and are about layout, not speed.
- No frame-hitch measurement, no launch-time measurement, no device.
