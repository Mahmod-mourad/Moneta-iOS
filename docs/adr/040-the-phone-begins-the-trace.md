# ADR 040: The phone begins the trace

Date: 2026-12-31. Status: accepted.

## Context

One transfer passes the app and four programs of the backend, and half of it happens after the app got its answer. When somebody
says "it hung", the log of the phone and the traces of the servers have to be about the same request.

## Decision

- **Every request carries the W3C header `traceparent`.** The backend goes on with it (its decision 024), so one search shows the
  request, the services behind it, the worker and the push.
- **The id of the trace is the request id without its dashes.** The log line on the phone has the request id already, so nothing
  new has to be written down there, and nobody has to keep a table of two ids.
- **A repeat of the same request stays in the same trace.** Three tries of one tap are one story.
- **A new id for each request, never one for the person, the phone or the session.** A trace cannot be used to follow somebody.
- **A caller cannot set the header.** It is in the list of the client's own headers, with `Authorization`.

## Rejected

- **The OpenTelemetry SDK for Swift.** It would also send what the phone measured. That needs a place that takes data from phones, and
  a word in the privacy text, to answer questions that the servers' half answers already.
- **Only `X-Request-ID`.** The backend writes it in its logs, but the steps in the trace are joined by the trace id.

## Consequences

- The time on the network and on the phone is not in the trace. It begins where the gateway gets the request.
- The mock bank ignores the header.
