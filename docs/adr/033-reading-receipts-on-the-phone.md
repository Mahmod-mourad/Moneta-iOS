# ADR 033: Receipts are read on the phone, and the person decides

Date: 2026-12-24. Status: accepted.

## Context

A person takes a picture of a receipt and wants it kept with its transaction. The text comes from a crumpled piece of paper, in English,
Arabic or German, so some of what is read will be wrong. A wrong amount that looks right is worse than none.

## Decision

- **Apple's Vision reads the text on the phone**, with English, Arabic and German, and without language correction, which changes numbers.
- **Plain Swift rules find the shop, total, currency and date in the lines.** They return candidates with a certainty (clear, please check,
  only a guess), never one silent answer. The certainty is made of points for how a value was found. It is not a measured probability.
- **Nothing is kept until the person taps Save.** The review shows where each value was found in the picture, and every field can be changed.
- **A receipt never changes a transaction and never moves money.** Transactions with this amount (up to 20% more for a tip) from one day before to
  seven days after are offered. None is chosen in advance.
- **Pictures are made smaller while they are decoded** (2,400 pixels on the long side), and lose the place and time that the camera wrote into them.
- **A store that cannot be opened is reported and not reset.** The caches in this app are deleted when they are damaged, but here is the only copy.

## Rejected

- **A language model that reads the receipt.** The on-device model does not list Arabic, and a model may write a number that is not on the paper.
  It would also break the rule that a model never makes an amount (ADR 020).
- **A cloud service for receipts.** It would read better, and it would get a picture of what the person bought, and where.
- **Choosing the best transaction by itself.** Two coffees on one day have the same amount.

## Consequences

- How well real receipts are read is **not known**. The rules were written against 12 text fixtures and 5 drawn pictures that I made myself.
  They pass all of them, which says that the rules do what they were written for, and nothing more.
- Of a scan with several pages only the first is used.
- The list of purchased things is not read.
