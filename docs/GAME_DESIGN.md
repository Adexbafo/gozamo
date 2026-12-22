# GoZaMo (Goal Zap Monero) — Game Design Document

## Overview
Free-to-play, privacy-first Nostr football prediction game where Bitcoiners predict real football matches by zapping sats (Lightning) and tipping Monero (XMR).

## Identity & Privacy (Nostr)
- Create a new Nostr account (`nsec` generation with explicit backup confirmation).
- Sign in with existing Nostr accounts via:
  - Local key (`nsec` stored securely on-device, never sent to Laravel).
  - Amber (NIP-55).
  - Remote signer (`nbunker` / NIP-46).
- Privacy indicators for active signer mode and relay/Tor routing status.

## Prediction Mechanics & Limits
- **Minimum prediction:** 500 to 2,000 sats (or XMR equivalent), depending on fixture.
- **Maximum prediction:** 5,000+ sats (or XMR equivalent), scaling with match popularity and teams involved.
- **Maintenance Fee (M.F.):** 5%–10% deducted from each match pool before payout distribution.

## Weighted Payout Formula
At the end of a match, the net pool (total sats or XMR minus M.F.) is distributed only to users with the correct prediction. Wrong predictions receive nothing.

Weight factors:
- Base team/match weight (e.g., underdog multiplier).
- Early-entry bonus based on when the user joined the prediction.

```text
Payout_i = Net_Pool * (w_i * s_i) / sum(w_j * s_j)
```

## Claims
Winners log in to the Claim Center to withdraw their sats (Lightning invoice / LNURL-withdraw) or XMR (Monero subaddress).

## Supporters Clubs
In-game community groups per football club for fans to chat about their team and share pinned match predictions.

## Tech Stack & Monorepo Layout
- `mobile/`: Flutter frontend (Android, iOS, Desktop/Linux).
- `backend/`: Laravel REST API, fixture sync, ledger, and payout/claim logic.
- `docs/`: Game specs and API contracts.
