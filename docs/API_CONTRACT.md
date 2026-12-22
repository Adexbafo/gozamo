# GoZaMo Backend API Contract (v1)

## Core Architecture & Privacy
- **Zero Custody of User Keys:** Laravel never stores user `nsec` keys, seed phrases, or NWC connection URIs.
- **Nostr Auth (NIP-98 / Challenge):** Users authenticate with signed Nostr events; backend stores `pubkey` (hex) and optional `npub`.
- **Payments:**
  - **Lightning (sats):** Entry via backend-generated BOLT11 invoice (paid by user via NWC or any wallet). Payout via user-provided BOLT11 invoice or LNURL-withdraw.
  - **Monero (XMR):** Entry via unique deposit subaddress (tracked via view-only wallet). Payout via user-provided Monero subaddress.

## Auth Endpoints
- `POST /api/v1/auth/challenge` -> returns `{ nonce, expires_at }`
- `POST /api/v1/auth/verify` -> accepts signed Nostr event (`pubkey`, `sig`, `created_at`, `kind`, `tags`, `content`), returns Sanctum bearer token.
- `GET  /api/v1/me` -> returns authenticated player profile (`pubkey`, `npub`, stats).

## Fixtures & Pools
- `GET /api/v1/fixtures` -> query params: `status` (`upcoming|live|settled`), `search`.
  - Returns fixture details, dynamic `min_sats`, `max_sats`, `fee_bps` (500-1000 = 5%-10%), `base_weight`, `early_bonus_pct`, and pool totals.
- `GET /api/v1/fixtures/{id}` -> full match details and current pool breakdown.

## Predictions (Atomic & Immutable Snapshots)
- `POST /api/v1/fixtures/{id}/predictions`
  - Body: `{ side: "home|draw|away", rail: "sats|xmr", stake_sats: int }`
  - Server validates `min_sats <= stake_sats <= max_sats`, locks in snapshot of `fee_bps`, `match_weight`, and `early_bonus_pct`, and creates a `pending_payment` prediction.
  - Returns `{ prediction_id, payment_rail, payment_request (BOLT11 or XMR subaddress), expires_at, breakdown }`.
- `GET /api/v1/predictions/{id}` -> poll payment status (`pending_payment|active|won|lost|expired`).
- `POST /api/v1/webhooks/payments` -> internal/verified webhook to mark a prediction `active` once invoice/subaddress settles.

## Claims & Weighted Payouts
- `GET  /api/v1/claims` -> lists user predictions (`pending_claim`, `claimed`, `active`, `lost`) with plain-language settlement breakdown.
- `POST /api/v1/claims/{prediction_id}/withdraw`
  - Body: `{ rail: "sats|xmr", destination: "lnbc... or 4/8... XMR subaddress" }`
  - Validates destination format, transitions `pending_claim` -> `processing` -> `claimed` inside a DB transaction, and returns payout receipt.

## Supporters Clubs
- `GET  /api/v1/clubs` -> list/search clubs with `is_joined` flag.
- `POST /api/v1/clubs/{id}/join` & `DELETE /api/v1/clubs/{id}/leave`
- `GET  /api/v1/clubs/{id}/messages` & `POST /api/v1/clubs/{id}/messages`
