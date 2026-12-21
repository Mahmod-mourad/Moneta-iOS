# 013 — Shared error mapping and one session client

Date: 2026-12-21
Status: Accepted

## Context
Accounts and Transactions need authenticated calls and the same mapping from `APIError` to `AppError` that Auth had. ADR 004 said to extract it at the third user.

## Decision
- A small package `NetworkingBridge` (depends on `Core` and `MonetaNetworking`) holds the mapping.
- `AuthModule` exposes its session `APIClient`; the app passes it to each feature. Features do not depend on Auth.

## Alternatives considered
- **The mapping in `Core`.** Rejected: `Core` would depend on networking.
- **Every feature depends on Auth for a client.** Rejected: it couples all features to sign-in.

## Consequences
- Easier: one token store, one refresh for the whole app.
- Harder: one more package.
