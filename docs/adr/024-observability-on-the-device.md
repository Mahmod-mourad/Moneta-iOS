# ADR 024: Counts and health reports stay on the device

Date: 2026-12-24. Status: accepted.

## Context

A banking app needs to know that something broke, but its events are about someone's money. There is no server
that could receive them, and this is a demo.

## Decision

- **Events are a closed enum** (`AnalyticsEvent`). A case may carry only another closed enum, so there is no place for an
  amount, a name, an IBAN, a question or free text. A new event needs a new case, which a reviewer sees.
- **Features do not know about counting.** Transfers and Insights report a small public enum through a closure, and
  the app maps it (`Telemetry`).
- **Only counts per day are kept**, for today and the 13 days before it, in the signed-in person's own folder, which is
  left out of backups. They are deleted at log out and when someone else signs in. Work that finishes after its person has
  left is not counted.
- **Health reports come from MetricKit** through `MXMetricManager`. Only counts, times, sizes, the app version and the
  number of a crash signal are kept, for the last 30 reports. They describe the app, so a log out does not delete them. A crash report can hold text from an exception, so its text and call stacks are dropped.
- **Feature flags** are a JSON file in the app, for Ask Moneta and category suggestions. A flag that is missing or
  a damaged file means "on". Debug builds can turn one off with `-flagOff`.
- **Nothing is sent.** The counts are on a Diagnostics screen in debug builds only.

## Rejected

- **A third-party analytics or crash SDK.** It would send data to another company, and needs consent and a changed
  privacy manifest, to answer questions nobody is asking about a demo.
- **Events as a name with a dictionary.** Easier to add to, and the easiest way for an IBAN to end up in a log.
- **`MetricManager`, new in iOS 27.** The app supports iOS 26, where only `MXMetricManager` exists.
- **Remote flags.** They need a server and a rule for being offline. A bundled file shows the same seam.

## Consequences

- Dropping call stacks means a crash is counted but cannot be diagnosed from this data. Xcode's Organizer is where
  that would be done for a published app.
- The flags cannot be changed after a build is out, so they are not a kill switch.
- MetricKit delivers about once a day and only on a real phone. The conversion is tested with made-up
  reports; a real delivery has not been seen.
