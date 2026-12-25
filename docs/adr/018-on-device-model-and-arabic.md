# ADR 018: On-device model for English, rules for Arabic

Date: 2026-12-23. Status: accepted.

## Context

Ask Moneta turns a spending question into a structured query and suggests a category. Checked on
2026-12-23 with Xcode 27.3 (iOS 27.3 SDK), on macOS 27.2.1 and the iOS 27.2 simulator:

- `SystemLanguageModel.default.availability` is `available` on both.
- `supportedLanguages` does not contain Arabic, and `supportsLocale(ar_EG)` is `false`.
- Unavailable reasons in the SDK: `deviceNotEligible`, `appleIntelligenceNotEnabled`, `modelNotReady`.
- Structured output with `@Generable` works in the simulator. The very first request failed once with a
  `SensitiveContentAnalysisML` asset error and did not fail again in 12 later requests.
- Those 12 requests (6 questions, twice; half in Arabic) all gave the expected category and period,
  about 1 to 5 seconds each. This is a smoke test, not an accuracy figure.

Not verified: a real device, memory and energy cost, context limits in practice, iOS 26.

## Decision

The model is used only for languages it reports as supported. Arabic questions, and any question when the
model is unavailable or fails, go to a deterministic on-device rules parser. Both produce the same
`SpendingQuery`, which is validated and then run by `Decimal` code. The model never produces a number.

## Rejected

- **Send Arabic to the model anyway.** It worked in the smoke test, but Apple does not list the language,
  so it could change with any OS update and we could not say it is supported.
- **Send Arabic to the server provider.** That would make Arabic depend on data leaving the
  device. No server provider is built, and one would have to be opt-in.

## Consequences

Arabic understands fewer ways of asking than English. The screen shows the interpreted filters, so a wrong
reading is visible. [limitations.md](../limitations.md) says this.

## Update, same day: rules first, and what was measured

The order changed: the fixed rules read every question first, because their reading is exact and testable.
The model only gets a question the rules could not read, and only if it has a money word and nothing a query
cannot express (an exception, a comparison, a number, a known shop or account name). No transaction text is sent to it for a question. Category suggestions do send it one shop name (ADR 022).
Both stay on the device.

Measured in the iOS 27.2 simulator, one run, 15 held-out English questions the prompt was not tuned on:
9 of 10 spending questions got the right category, but only 1 of 5 other requests was refused ("delete my
data" was read as a rent question). So the model's own refusal is not trusted; the money-word check was
added after this run and is covered by tests, not by a new blind measurement. About 1.5 seconds per answer.

## Second update, same day: the model only names categories

A review ran ordinary questions through the real model and got wrong figures. "How much did I spend last
year" became rent and utilities for last month, and "how much did I spend at Vapiano" became all dining. A
list of forbidden words could not catch every case.

Now code reads the whole question: the period, the kind of answer, the shop and the account. The model is
asked only when every other word is known and the rest are on a short list of everyday words ("flat",
"films", "streaming"). It returns only categories. The answer is refused if it drops a category that code
had read, or names more categories than the question has words for.

Rejected: keeping the model's period and checking it against the question, which needs the same parser and
adds a way to be wrong. The cost is that fewer free-form questions are answered. The measurement in the
first update was made on the older design and does not describe this one.

Measured again on the new design (iOS 27.2 simulator, one run, the same questions, rules and model together):

| Set | Money questions answered right | Other requests refused | Wrong answers |
|---|---|---|---|
| Held-out (10 + 5) | 3 of 10 | 5 of 5 | 0 |
| Development (11 + 4) | 5 of 11 | 4 of 4 | 0 |

The money questions that were not answered got "I did not understand". These sets were seen before this
design was made, so they are no longer a blind test.

## Third update, 2026-12-24: a switch and a time limit

- **A switch in Settings** turns the model off. It is on by default, because nothing leaves the device. When
  it is off the model is never called: the rules still answer, suggestions come from keywords only, and the
  Ask screen says why a question was not understood. The choice is kept per phone, not per person.
- **A 10 second limit** on each model request. After it the app stops waiting, even if the request ignores
  cancellation, and says the model took too long. A suggestion falls back to keywords.

Rejected: a task group for the limit. It waits for all its children, so a stuck request would still block.
Not verified: whether an abandoned request keeps using power after the app stops waiting for it.

## Fourth update, 2026-12-24: every everyday word needs a category

A security review found that the model could leave out part of a question. "How much did I spend on films and
medicine" could have been answered with the total for medicine alone, which looks right and is too small. Now
the number of new categories must equal the number of everyday words, or the answer is refused. Code checks
the count, not whether each category fits its word, so a wrong category can still give a wrong figure. The
screen shows the categories used and says the reading is AI-generated. The cost is
that two words for one category ("power and water") are refused as well.

Measured again (iOS 27.2 simulator, one run, the same questions, no longer blind):

| Set | Money questions answered right | Other requests refused | Wrong answers |
|---|---|---|---|
| Held-out (10 + 5) | 2 of 10 | 5 of 5 | 0 |
| Development (11 + 4) | 4 of 11 | 4 of 4 | 0 |

So the model adds little today. Most of the unanswered questions never reach it, because they hold a word
that code does not know. That is the price of making a wrong figure less likely.
Code refused all 9 other requests before the model was asked, so this says nothing about the model's own
refusals.

Also since that review: for a question, the switch is read again after the model answers, so turning it off
drops an answer that was on its way. A suggestion already being worked out can still appear. A suggestion
waits 4 seconds for the model instead of 10.

## Fifth update, 2026-12-24: one vocabulary per language

German was first added to the same word list as English and Arabic. A review found that this broke the main promise: "hat",
"fur" and "MIT" are harmless little words in German (*hat*, *für*, *mit*), so "How much did I spend on a hat?" was answered
with all spending. Now each question is read with one vocabulary at a time, and an answer is given only if all vocabularies
together find exactly one reading. English and Arabic stay in one vocabulary, because people mix them and share no words.

Rejected: a list of words to refuse in English. It has to be complete to be safe, and nobody can know that it is.
Rejected: choosing the vocabulary from the language of the app. People ask in another language than the one of the menus.

Two things German does differently: "in Essen" is refused, because Essen is a city and also means food, and "habe ich" needs a
word for paying or earning, because "Wie viele Abos habe ich?" asks what there is and not what was paid.

A later review found budget questions that were answered with past spending: "How much may I spend on food?" was read as the
month of May, and "Wie viel Geld habe ich für Ausgaben" as spending. "may I", "have I to", "to spend" and "to pay" are refused
now, and with "habe ich" only a word for something already paid or earned counts.

## Sixth update, 2026-12-24: balance words need a payment

That list of phrases was too narrow: "How much may the rent cost" and "How much money is in my account for spending" were still
answered. Two rules replace most of it. "May" is a month only after "in", "for" or "في". And "have", "money", "account", the name
of an account and their Arabic and German counterparts ask what is there, so the question also needs a word for something paid,
such as "spent" or "صرفت". "Expenses" is not such a word.

The cost is that some fair questions are refused, such as "Wie viele Ausgaben habe ich im Mai" or "my payments from my account".
Refusing is the safe side. The rules are tested on examples and are no proof: another wording may still be misread, which is why
the answer always shows how the question was read.

## Seventh update, 2026-12-25: Standard and Gulf Arabic

The Arabic words were Egyptian, like the examples on the screen, but the rest of the app speaks Standard Arabic. "كم صرفت هذا الشهر؟"
was not understood, because "كم" was not on the list, and neither was "مرافق", the name the app itself shows for Utilities. The rules
now know the Standard words and the first words that people in the Gulf use ("وش", "شكثر", "هالشهر"). Vowel marks and stretched
letters are dropped before the words are compared, because the keyboard writes "يومًا" by itself.

On 30 everyday Arabic questions that I wrote, 6 were read before and 30 are now. I wrote the words and the questions, so this is no
blind test, and nobody from the Gulf has checked the words. A test now asks about every category by the name on the screen, in each language.

"ما" stays unknown when it stands alone. It asks "what" in Standard Arabic and says "not" in everyday speech, so "ما صرفت هذا الشهر"
has two meanings. Only fixed phrases such as "ما هو" and "ما أكبر" are read.

One question had been answered wrongly: "دفعت كام عملية الشهر ده" asks how many payments there were, and got their sum.

**Rejected:** cutting off endings such as "ي" (my) to find the word behind them. It would accept words that nobody has looked at, and
the promise is that an unknown word gives no figure.
