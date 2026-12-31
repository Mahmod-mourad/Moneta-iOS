# ADR 039: A question goes to the bank's assistant only by hand

Date: 2026-12-31. Status: accepted. Builds on [ADR 018](018-on-device-model-and-arabic.md) and [ADR 020](020-model-never-computes-money.md).

## Context

Ask Moneta reads a question on the phone, with fixed rules and sometimes Apple's model. It cannot read every question, and it cannot compare
two months or explain a fee. The backend has an assistant that can: a language model there picks a tool, and code in the bank looks up the figures.
But a question can say a lot about a person, and until now this app promised that questions never leave the phone.

## Decision

- **The phone answers first.** Only when it cannot read the question does the screen offer to send it to the bank. The text says that the question leaves
  the phone, and nothing is sent before the tap.
- **The words and the amounts are kept apart.** The bank sends the model's sentence and, beside it, the result of each tool. The rows on the screen
  come from those results, so they are right even when the sentence is wrong. When the bank held the sentence back because it had an amount that no tool gave,
  the screen says so and shows the figures.
- **A result is read exactly or not at all.** One amount with three decimals, or one unknown currency, and that card is left out. The screen says that something is missing.
- **The answer is a stream** (server-sent events), because the model can take half a minute. `APIClient.events` reads it with the same sign-in and
  token refresh as every other request. It is never repeated by itself: every question costs the bank time.
- **One question, no conversation, nothing saved.** A new question removes the answer to the one before it.
- **Only the question and the time zone are sent.** The time zone decides where "last month" begins.

## Alternatives considered

- **Send every question to the bank.** Simpler, with one kind of answer. Rejected: the common questions would leave the phone for no reason and would not work offline.
- **Send it automatically when the phone cannot read it.** One tap less. Rejected: the person would not know that it left.
- **Take the figures out of the sentence.** Rejected for the reason in ADR 020: a model wrote it.
- **A conversation, as in the React Native app.** It makes "and the month before?" possible. Left out: here the phone reads most questions, and it knows nothing of what the bank said before.

## Consequences

- "Your questions are not sent anywhere" was removed from the settings and from [privacy.md](../privacy.md). What stands there now is true for both ways.
- With the mock bank the assistant is a script that knows a few questions. With the backend it is a real, small model on the same computer, which can take half a minute.
- The switch in Settings turns off Apple's model only. The bank's assistant has none, because it is never used without a tap.
