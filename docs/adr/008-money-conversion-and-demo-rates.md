# 008 — Money conversion, rounding and demo rates

Date: 2026-12-21
Status: Accepted

## Context
Home shows one total for accounts in several currencies. There is no rate service.

## Decision
- Amounts are `Decimal`. Server amounts are read from strings and refused if they are not exact to two decimals.
- Fixed demo rates to EUR, built from integers. The screen says they are demo rates.
- Each balance is converted at full precision, the results are added, and the sum is rounded once, halves away from zero.
- A currency with no rate means no total.

## Alternatives considered
- **Rounding each converted balance.** Rejected: the error adds up and the total depends on how money is split.
- **A live rate API.** Rejected: a real dependency and key for a mock bank.

## Consequences
- Easier: the total is deterministic and tested.
- Harder: the rates are wrong by today's market, on purpose.
