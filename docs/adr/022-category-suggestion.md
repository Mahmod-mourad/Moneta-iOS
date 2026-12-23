# ADR 022: Category suggestion from keywords and the on-device model

Date: 2026-12-23. Status: accepted.

## Measured

120 invented merchant names, 6 English and 4 Arabic for each of 12 categories, iOS 27.2 simulator, one run
(`CategoryEvaluation`):

| Approach | English right (of 72) | Arabic right (of 48) |
|---|---|---|
| Keyword rules | 65 (66 answered) | 47 (47 answered) |
| On-device model, limited to the known categories | 61 (69 answered) | not asked (language unsupported) |
| What is shown (both combined) | 64 (65 answered) | 47 |

The keyword figures are inflated: the same author wrote the names and the keywords, so they say the list
covers its own examples, not real bank data. The model was not tuned on these names. No Core ML
classifier has been trained or compared.

## Decision

Show a suggestion when the two agree (high) or only one answers (medium), and nothing when they disagree.
A row that already has a known category is only questioned on a high-confidence suggestion. Nothing changes
until the person accepts.

## Rejected

- **The model's own confidence.** It is not calibrated.
- **The model alone.** It has no Arabic and answered some names wrongly.
