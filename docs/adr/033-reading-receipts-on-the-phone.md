# ADR 033: Receipts are read on the phone, and the person decides

Date: 2026-12-24. Status: accepted.

## Context

A person takes a picture of a receipt and wants it kept with its transaction. The text comes from a crumpled piece of paper, in English,
Arabic or German, so some of what is read will be wrong. A wrong amount that looks right is worse than none.

## Decision

- **Apple's Vision reads the text on the phone**, with English, Arabic and German, and without language correction, which changes numbers.
- **Plain Swift rules find the shop, total, currency and date in the lines.** They return candidates with a certainty (clear, please check,
  only a guess), never one silent answer. The certainty is made of points for how a value was found. It is not a measured probability.
- **Lines that disagree lower each other.** Two different totals of the same kind, an amount with a loose digit before it ("1 234,50"), or a total
  that got smaller later are never called clear, and the other values are offered.
- **A total is only clear when nothing around it speaks against it.** Its line may hold words for a total, tax, a currency and the amount, and nothing else ("Total km 12.50" is not clear).
  Every amount after it must fit: the same amount on the card slip, cash with its change, or the tax in it. Tax below a total that was not paid in the same amount is a doubt, because it may come on top. With a line such as "REFUND" on the paper nothing is clear, unless it reads like a rule of the shop ("no refund without receipt"). A line that says that tax comes on top ("plus VAT", "+ 19% MwSt") is a doubt even without an amount. Below a total with cents, numbers without cents count only when two of them add up to it, because they are often codes. The first versions had a list of words that put a total in doubt, such as "voucher".
  Each review found receipts that the list did not know, so the rule was turned around. The cost is that some right totals are only "please check", for example above a suggested tip or "You saved 3.00". Not covered: an amount above the total under a word the rules do not know, and one number without cents below it, unless it has a minus, a currency or a word such as "to pay".
  "Amount" is a total only when no better word is on the paper. A larger "grand total" or "total with tax" after a "total" wins and can be clear. A wrong total that is called clear is the worst thing this feature can do.
- **A tilted photo is turned straight before lines are made**, because at 4 degrees the word "total" stands next to the amount of another line.
- **The day is kept as a day and not as a moment.** Midnight in Cairo is the day before in London, and the paper says the same in both.
- **Nothing is kept until the person taps Save.** The review shows where each value was found in the picture, and every field can be changed.
- **A receipt never changes a transaction and never moves money.** Up to three transactions are offered: with this amount, or up to 20% more
  for a tip if the shop's name fits too, from one day before to seven days after. None is chosen in advance.
- **Pictures are made smaller while they are decoded** (6 million pixels in all, so that a long receipt stays wide enough to read), and lose the place and time that the camera wrote into them.
- **A store that cannot be opened is reported and not reset.** The caches in this app are deleted when they are damaged, but here is the only copy.
  For the same reason a receipt is refused, with a message, when the person's folder cannot be made.

## Rejected

- **A language model that reads the receipt.** The on-device model does not list Arabic, and a model may write a number that is not on the paper.
  It would also break the rule that a model never makes an amount (ADR 020).
- **A cloud service for receipts.** It would read better, and it would get a picture of what the person bought, and where.
- **Choosing the best transaction by itself.** Two coffees on one day have the same amount.

## Consequences

- How well real receipts are read is **not known**. The rules were written against 12 text fixtures, more than 200 short cases with difficult totals and 5 drawn pictures that I made myself.
  The tests for all of them pass. One text in six and one picture are not receipts, and for the blurry picture passing only means that no wrong value is called more than a guess. This says that the rules do what they were written for, and nothing more. In the drawn pictures Vision itself is only half sure of most lines, so not one value of the five is called clear.
- Pages that were scanned in one go become one picture, one under the other. With many pages each one gets fewer pixels.
- A refund is not recognised as one. A total that is alone in its line and clearly negative (`-5.00`, `-€ 5.00`, `5.00-`, `5.00 EUR -`, `(5.00)`) is left out and the person has to write it. After a
  dash with a space it is offered, but not as clear. Without any sign it is read as a payment.
- The list of purchased things is not read.
