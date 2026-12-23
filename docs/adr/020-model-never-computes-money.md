# ADR 020: The model never computes or moves money

Date: 2026-12-23. Status: accepted.

## Decision

- Every number on screen comes from Swift code using `Decimal`. A model may only pick a category, turn a
  question into a query, or word facts that the code already computed.
- Nothing a model returns changes data or moves money. A suggestion is applied only when the person accepts
  it. Insights gets no way to create or confirm a transfer.
- Model output and transaction text are untrusted input and are validated before use.
- Answering happens on the device by default. Sending anything off it is opt-in.

## Rejected

- **Let the model add up the matching transactions.** It can be wrong in a way that looks right, and it
  cannot be tested.

## Consequences

The feature can only answer what a query can express. Anything else gets "I did not understand", not a
guess.
