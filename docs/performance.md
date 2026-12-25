# Performance and memory

Unless a section says otherwise, the numbers come from the iPhone 18 Pro simulator, iOS 27.2, Debug build, on one Mac. Nothing here was
measured on a device. Simulator numbers are good for comparing two versions of the same code and poor for
saying how the app feels on a phone.

## What was measured

### Scrolling 10,000 rows (module 3)

`ScrollPerformanceUITests`: 10,000 generated rows already loaded, four fast swipes, five iterations each.
Frame hitches were not measured.

| Metric | UIKit list | SwiftUI `List` |
|---|---|---|
| Peak memory, 2026-12-21 | 97 MB | 124 MB |
| CPU time, 2026-12-21 | 3.52 s | 3.61 s |
| Peak memory, 2026-12-24 | 78 MB (deviation 6.6%) | 85 MB (3.0%) |
| CPU time, 2026-12-24 | 3.81 s | 3.90 s |

The raw results are not stored in the repository: run `ScrollPerformanceUITests` to produce them again.
The first run showed about a fifth less memory, and that is why the long list is UIKit
([ADR 011](adr/011-uikit-transaction-list.md)). The second run, on the current app and Xcode 27.3, shows about 8% less, which is
close to the noise. Quote the second.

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

Measured again on 2026-12-24 on the current app and Xcode 27.3: average **2.92 s**, deviation 1.9%. The difference to the first
run is within its noise.

### On-device model (module 12)

`ModelPerformance` (`TEST_RUNNER_MODEL_PERF=1`), iOS 27.2 simulator on an M1 Mac with 16 GB, Debug build,
2026-12-24. Seven requests of each kind, three runs with the Mac otherwise quiet:

| Request | First | Median of the next 6 | Slowest of those |
|---|---|---|---|
| Name the category in a question | 3.6 to 4.4 s | 0.96 to 1.13 s | 0.98 to 1.23 s |
| Suggest a category for a shop | 0.70 to 0.90 s | 0.61 to 0.69 s | 0.67 to 0.74 s |

The shop requests ran second, so their "first" already had the model loaded. Parsing one
sample question with a parser that is already built takes under 0.1 ms. The app builds the parser again for
each question, and that was not measured. The app's own memory
grew by about 3.5 MB over the seven questions. The model itself runs in a
system process and its memory was **not** measured.

On a busy Mac the same requests took up to 17 s, which is longer than the app waits (10 s for a question, 4 s
for a suggestion, ADR 018). In two of those
earlier runs the first question also failed, with "Simulator is not supported" from Apple's safety model in the log.

### Loading a long history (module 14, before and after)

Asking about a year of spending, or sorting by oldest, pages in the whole history. The code read the **whole** saved
list again after every page (questions) or every fifth page (the list), so the time grew faster than the history.
Now the pager only asks how far back it got, and the list is updated after 5, 10, 20, 40... pages.

`HistoryPerformance` (`TEST_RUNNER_HISTORY_PERF=1`), iPhone 18 Pro simulator, Debug build, a new store on disk, a fake
bank that answers at once, 100 rows a page, median of 3 runs, 2026-12-24:

| Rows | Question, before | Question, after | List, before | List, after | Paging alone |
|---|---|---|---|---|---|
| 1,000 | 0.25 s | 0.13 s | 0.15 s | 0.15 s | 0.14 s |
| 2,500 | 1.08 s | 0.33 s | 0.46 s | 0.42 s | 0.33 s |
| 5,000 | 3.69 s | 0.66 s | 1.24 s | 0.86 s | 0.67 s |

The network is not in these numbers. With a real one, 50 pages of waiting would matter more than either column.
`HistoryReadsTests` counts the reads, so the old behaviour cannot come back unnoticed.

### Time Profiler on the running app (module 14)

`bash scripts/time-profile.sh` records Time Profiler while a UI test signs in, loads 10,000 rows and starts to scroll.
40 seconds, Debug build, simulator, 2026-12-24:

- The app used 20.2 s of CPU, 13.3 s of it on the main thread. Very little of that is Moneta's own code.
- Loading the history: 2.0 s, off the main thread. About half of it is SwiftData saving pages.
- Giving the list its rows (`TransactionCollectionCoordinator.show`): 0.58 s on the main thread, over all updates.
- In an earlier 12-second recording of mostly scrolling, Moneta's own row code took about 10 ms.

The rest is the system: UIKit, SwiftUI and the accessibility calls that a UI test causes, which a person's use would
not. Nothing else stood out as worth changing. This was recorded after the change above, not before it.

### Working out a report (module 8)

`LoadReportTests` with `TEST_RUNNER_REPORT_PERF=1`: all totals, months, days and shops of one period from made-up rows over two years, median of
20 runs, iPhone 18 Pro simulator, Debug build, 2026-12-24. It runs in an actor, away from the main thread, and is kept until new rows are read.

| Rows | Month | Year |
|---|---|---|
| 10,000 | 6.6 ms | 33.6 ms |
| 50,000 | 30.8 ms | 148 ms |

Reading the rows from the store or the bank is not in these numbers.

`ScrollPerformanceUITests` with `TEST_RUNNER_MEASURE_SCROLL=1` scrolls the report of a year twice down and twice up, five times (iPhone 17e
simulator, Debug build, 2026-12-24, while another simulator was running tests):

| Transactions in the app | CPU time | Instructions | Peak memory | Tap on "Year" until it is shown |
|---|---|---|---|---|
| 120 | 1.91 s (deviation 5.4%) | 6.53 billion | 68 MB (0.1%) | 3.2 s |
| 10,000 | 1.95 s (3.7%) | 6.52 billion | 63 MB (6.2%) | 3.3 s |

So the number of transactions does not change what scrolling costs: the charts draw one bar per category, day or month. The last column has the
waiting time of the UI test in it. Whether frames are dropped on a phone was not measured.

### Pictures of receipts (module 10)

`MemoryTests` with `TEST_RUNNER_RECEIPT_MEMORY=1`, iPhone 18 Pro simulator, Debug build, 2026-12-25. What the system counts against the process
(`phys_footprint`), read every 2 ms while a picture is prepared:

| Picture | Extra memory at the highest point |
|---|---|
| JPEG, 8064 x 6048 (48 megapixels) | 86 MB |
| PNG, 8064 x 6048 | 77 MB (94 MB in an earlier run) |
| PNG, 14000 x 14000, a file of 2.5 MB | 87 MB |
| 1 scanned page of 3000 x 4000 | 40 MB |
| 10 scanned pages | 11 MB |
| 24 scanned pages | 19 MB |

Unpacked in full, the large PNG would be 748 MB, and 24 pages more than 1,000 MB, which is what the first version of the scanner code needed. Now a page is made small before the
next one is asked for. The first line of the pages includes what drawing needs once. The pages came from the test, not from the scanner, so what the
scanner itself keeps is not known. Ten photos of 48 megapixels, read by Vision and kept one after the other, left the process at 47.4 MB,
and it was at 47.0 MB before the first (43.0 and 43.3 MB in an earlier run). The pictures are plain white and were made by the test. The recognition may run in another process of the
system, and its memory was not measured.

## What was not done

- No Allocations trace. `xctrace record --attach` cannot find a simulator process. Recording all processes works, and is
  what `scripts/time-profile.sh` does for Time Profiler.
- No frame-hitch numbers. `XCTHitchMetric` ran on the long list but the result bundle holds no metric values on
  the simulator, so there is nothing to report.
- No device.
