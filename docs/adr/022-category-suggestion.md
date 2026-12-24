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
covers its own examples, not real bank data. The model was not tuned on these names.

The last row was measured before the Transfer rule below and without the app's 4 second limit. It was not
measured again.

## Decision

Show a suggestion when the two agree (high) or only one answers (medium), and nothing when they disagree.
A row that already has a known category is only questioned on a high-confidence suggestion. Nothing changes
until the person accepts.

## Rejected

- **The model's own confidence.** It is not calibrated.
- **The model alone.** It has no Arabic and answered some names wrongly.

## Update, 2026-12-24: Core ML compared, and not used

Two Create ML text classifiers were trained on 264 other invented names (22 per category, English and
Arabic) and scored once on the same 120 names (`scripts/category-classifier/run.sh maxent` or `bert`, on
the Mac):

| Classifier | English right (of 72) | Arabic right (of 48) | Model file |
|---|---|---|---|
| Maximum entropy | 43 | 31 | 8 KB |
| Maximum entropy, only when over 50% sure | 25 (28 answered) | 17 (17 answered) | |
| BERT embedding | 49 | 5 | 1.3 MB |
| BERT embedding, only when over 50% sure | 43 (62 answered) | 0 (0 answered) | |

Training varies slightly: a second maximum entropy run gave 42 instead of 43 in English.

Both are behind the on-device model in English and behind the keywords in both languages, so neither is
in the app.

What this does not show: that Core ML is a poor fit in general. The training set is tiny, and with a few
thousand real labelled rows the result could turn around. The BERT run used the default language setting,
which probably explains its Arabic score; that was not looked into. The training names were written by
someone who had seen the test names, so the scores are more likely too high than too low.
## Update, 2026-12-24: the model alone cannot suggest Transfer

Transfers are left out of spending totals (ADR 020). A shop could choose a name that talks the model into
"Transfer", and a tap on accept would hide that payment from the totals. So Transfer is only suggested when
the keywords say it too. Whether a crafted name really steers the model was not tested.
