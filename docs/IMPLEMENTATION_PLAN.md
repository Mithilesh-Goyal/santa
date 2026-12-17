# Santa: implementation plan

## Stack (verified in this environment)

| Piece | Choice |
|---|---|
| Ruby | 3.4.13 (`.ruby-version`) |
| Rails | 8.1.4.1 |
| DB | PostgreSQL 15 (any 14+) |
| Frontend | ERB + Hotwire (Turbo, Stimulus) via importmap, Bootstrap 5.3 compiled with dartsass (no Node needed) |
| Auth | Devise (database_authenticatable, registerable, rememberable, validatable, lockable) |
| Abuse protection | rack-attack |
| Tests | RSpec, FactoryBot, Capybara (rack_test) |
| Deploy | Docker + Render blueprint (`render.yaml`) |

No Pundit: authorization is a single rule ("an admin only ever touches events reachable through `current_user.events`"), enforced in one base controller. Solid Queue/Cache/Cable are not used: there are no background jobs and no email delivery, so they would only add moving parts.

## Modules

1. **Accounts** – admin register/login/logout, lockout after failed attempts, optional closed registration.
2. **Events** – CRUD, `draft → assigned` status machine, optional expiry.
3. **Participants** – add one / bulk add, rename, remove (draft only), per-participant invitation token.
4. **Assignment engine** – `Draw::AssignmentGenerator` (derangement) and `Draw::AssignmentResetter`.
5. **Invitations (public)** – token lookup, reveal, tracking of opened / viewed.
6. **Admin results + audit trail**.
7. **Platform** – rate limiting, CSP, errors pages, health check, deployment.

## Schema

```
users          email*, encrypted_password, name, role(enum), failed_attempts, locked_at, unlock_token, remember_created_at
events         user_id → users, name, status(draft|assigned), assignments_generated_at, expires_at
participants   event_id → events, name (unique per event, case-insensitive),
               email?, invitation_token_digest* (SHA-256, unique), invitation_token_secret (AR-encrypted),
               invitation_token_created_at, opened_at, assignment_viewed_at
assignments    event_id, giver_id, receiver_id
               UNIQUE(event_id, giver_id), UNIQUE(event_id, receiver_id), CHECK(giver_id <> receiver_id),
               composite FKs (giver_id,event_id) and (receiver_id,event_id) → participants(id,event_id)
audit_events   event_id, user_id, action, metadata(jsonb), created_at
```

The composite foreign keys make it impossible, at the database level, for an assignment to link participants of a different event than the assignment itself.

### Token storage decision
The database stores a SHA-256 **digest** (used for lookup) and also an **encrypted** copy (Active Record encryption, keys derived from `SECRET_KEY_BASE`) so the admin can re-copy links later. A database dump alone does not reveal usable links; a dump plus the application secret would. If you prefer digest-only, per-link "regenerate" already exists, so removing the encrypted column is a small change.

## Assignment algorithm

Rejection sampling over uniformly random permutations: shuffle (Fisher–Yates with `SecureRandom`) the participant ids, accept if no position maps to itself. The accepted permutation is **uniform over all derangements** (≈ 36.8 % acceptance for large n, 50 % for n = 2, so ~2.7 tries on average). A permutation is a bijection, so "everyone gives exactly once / receives exactly once" holds by construction; it is also re-verified before saving. All rows are written with one `insert_all` in a single transaction while holding a row lock (`SELECT … FOR UPDATE`) on the event, and unique indexes are the final safety net.

## Routes

```
GET  /                                   home
GET  /up, /health                        health checks
/admin/login|register|logout             Devise
GET  /admin                              dashboard (events)
resources /admin/events                  new create show edit update destroy
  POST   participants, participants/bulk
  PATCH/DELETE participants/:id
  POST   participants/:id/regenerate_link
  GET    assignments/new                 confirm generation
  POST   assignments                     generate
  GET    assignments                     full mapping (admin only)
  GET    assignments/confirm_reset       confirm reset
  DELETE assignments                     reset (typed confirmation)
GET  /invitations/:token                 participant landing
POST /invitations/:token/reveal          participant result
GET  /403 /404 /422 /500                 error pages
```

## Threats considered

| Risk | Mitigation |
|---|---|
| Guessing another participant's link | 192-bit random token, only digest queried, throttling of the invitation endpoints per IP |
| IDOR on admin objects | Every lookup starts from `current_user.events`; other admins' ids → 404 |
| Mapping leak to participants | Participant controller only loads the participant's own assignment; no mapping in HTML/JS/JSON; `Cache-Control: no-store`, `noindex`, `Referrer-Policy: no-referrer` on invitation + admin pages |
| Double / concurrent generation | Row lock + status check + unique indexes |
| Partial writes | Single transaction |
| Brute-force login | Devise lockable + rack-attack |
| XSS | ERB escaping, strict CSP with nonces |
| CSRF | Rails protect_from_forgery on all non-GET routes |
| Transport | `force_ssl`, HSTS, secure cookies in production |
