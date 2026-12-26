# ADR 020: The model never computes or moves money

Date: 2026-12-23. Status: accepted.

## Decision

- Every number on screen comes from Swift code using `Decimal`. A model may only name
  categories. Code reads the rest of the question (ADR 018) and writes the monthly text (ADR 023).
- Nothing a model returns changes data or moves money. A suggestion is applied only when the person accepts
  it. Insights gets no way to create or confirm a transfer.
- Model output and transaction text are untrusted input and are validated before use.
- Answering happens on the device. There is no server option. If one is added, it must be opt-in.

## Rejected

- **Let the model add up the matching transactions.** It can be wrong in a way that looks right, and it
  cannot be tested.

## Consequences

The feature can only answer what a query can express. Anything else gets "I did not understand", not a
guess.

## Update, same day: what a spending figure counts

- **Transfers** are left out unless the question names them. The bank gives payments to other people and
  moves between own accounts the same category, so both are left out.
- **Refunds** do not lower a figure. Dining 10.00 out and 5.00 back is shown as 10.00 spent, because the
  bank does not say which payment a refund belongs to. The rows under the figure show what was counted.
- **Income** is never mixed with spending. A question that asks for both is refused.
- **A row the app cannot read** (an unknown currency, a malformed amount) makes every period that reaches
  back to it incomplete, so no total is shown. Rejected: showing the total with a warning, because the
  number would be known to be wrong.

## Update, 2026-12-24: names of shops and accounts

A shop's name comes from the bank and is untrusted. A shop called "except" used to turn the refused question
"how much did I spend except dining" into the total of that one shop, and a shop called "Carrefour last month" took over
the question "how much did I spend at Carrefour last month". The rule now is that a name may make a question be
refused, but must not change the figure of one the rules can read:

- A shop or an account is read only after a place word, as in "at Carrefour" or "from my savings". "How much did I
  pay Carrefour" is not understood any more.
- A name is ignored when it has a reserved word (an exception, a comparison, a date) or a period in it, or is made
  only of numbers and words the rules know. So a shop really called "Next Door" cannot be asked about by name.
- The parser tries every reading of the question: with each name that fits and without it. Two different readings mean the
  question is refused. That is what makes the rule hold for names nobody thought of. `HostileNameTests` turns every run of
  words in eleven questions into a name and checks it.
- **Rejected:** a list of reserved words alone. No list is complete.
- **Rejected:** taking the longest or the shortest name that fits. With the longest, a crafted name takes over. With the
  shortest, "Blue Bottle Coffee" becomes the shop "Blue Bottle" with the category Dining.

**What is left:**

- After a place word, any other word that is also a shop's name is read as that shop: "on weekdays", "in Nov" or
  "on pizza". The answer shows the shop under "I understood".
- A shop whose name is only words the rules know, such as "Coffee", is read as the category.
- If one person's bank has both "Blue Bottle" and "Blue Bottle Coffee", asking about the longer one is refused.
