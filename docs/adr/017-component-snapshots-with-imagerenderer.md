# 017 — Component snapshots with ImageRenderer, no library

Date: 2026-12-22
Status: Accepted

## Context
The design system is used by every screen, and a change to a spacing, color or font token changes all of
them. Unit tests on token values do not show that a card looks wrong, or that an Arabic screen lost its
right-to-left layout. We want a failing test when a component's picture changes by accident.

## Decision
- Each component is drawn with SwiftUI's own `ImageRenderer` in four variants (English, Arabic dark,
  Arabic light, English at the largest text size) and compared with a PNG saved in the repository.
- A small helper in the test target (`Snapshot`) does the comparing. A channel may differ by 2 out of
  255, and up to 0.02% of the pixels may differ (the renderer gives identical pictures run after run). A radius
  change from 20 to 4 on one card moved 0.9% of the pixels and failed. Changing one digit of an amount moved
  0.1% to 0.35% and failed. Breaking the right-to-left direction failed 8 pictures. The first limit was 0.1%,
  and a review showed the one-digit change was only just over it, so it was tightened.
- Recording is a switch (`TEST_RUNNER_RECORD_SNAPSHOTS=1`). A run that records always reports an issue,
  so it cannot be left on.
- A picture that is one flat color fails. This is a guard, not a nicety: see below.
- The references are valid only on the pinned simulator (iPhone 18 Pro, iOS 27.2) with English as the only
  language of the device (`-testLanguage en -testRegion US`). A run with other languages fails and says so.

## Alternatives considered
- **A snapshot library (swift-snapshot-testing).** Rejected: a third-party package for one helper of about
  120 lines, in a project that keeps its dependency list short and audited. It would also be one more
  package to pin and review.
- **UI tests with screenshots.** Rejected for components: each needs a host screen and a running app, and
  they take seconds each. They stay for whole flows.
- **Assert on the view tree.** Rejected: SwiftUI gives no stable way to read it, and it would not catch
  a wrong color or spacing.

## Consequences
- Easier: a visual change shows up as a failing test with the new picture saved to a temp path.
- Harder: `ImageRenderer` cannot draw `ScrollView`, `ProgressView` or UIKit-backed views, which is why
  `DSTextField` and the loading button are not covered here (the UI tests cover them). The state views
  switch to a `ScrollView` when they do not fit, so the largest-text pictures are made tall enough that
  they fit. Without that the picture came out blank, and a blank reference would have passed forever.
- Harder: the references move when the OS changes how it draws text. Re-record on the new runtime and
  read every picture before committing.
- Changed on 2026-12-25: the first run on GitHub failed 25 of the 28 pictures. iOS makes a line of text taller
  when Arabic is among the languages of the device, which it was on the Mac where they were recorded. With
  English only, the same simulator drew GitHub's pictures without one different pixel. The references were
  recorded again that way, and the tolerance stayed as it was. `typesettingLanguage` was tried first and did
  not work: it changes nothing for texts that come from the string catalog.
- The first run found two real defects, which are fixed: a wrapped button label hugged the left edge, and
  had no room above and below.
