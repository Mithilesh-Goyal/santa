# 🎅 Santa

Santa is a Ruby on Rails app for running a Secret Santa draw with friends. An admin creates an event, adds participants, draws names in one click and shares a **private link** with each person. Each participant can reveal only their own recipient; only the admin sees the full mapping.

## Contents

1. [Overview](#overview) · 2. [Stack and versions](#stack-and-versions) · 3. [Prerequisites](#prerequisites) · 4. [Installation](#installation) · 5. [Environment variables](#environment-variables) · 6. [Running locally](#running-locally) · 7. [Tests](#tests) · 8. [Admin account setup](#admin-account-setup) · 9. [Deployment](#deployment-render) · 10. [Backups](#backups) · 11. [Security](#security-considerations) · 12. [Schema](#database-schema) · 13. [Algorithm](#assignment-algorithm)

## Overview

| Role | Can do |
|---|---|
| **Admin** (registered, password login) | Create/edit/delete events, add/bulk-add/edit/remove participants (before the draw), generate assignments, view the full mapping and who has opened/viewed their result, copy or share each personal link (copy, WhatsApp, email), issue a replacement link, reset a draw (typed confirmation, audit trail), manage many events |
| **Participant** (no account) | Open their personal link `/invitations/<token>`, press **Reveal My Secret Santa**, see who they give a gift to, come back to the same link later. Nothing else. |

Rules enforced by the code **and** the database: nobody is assigned themselves; everyone gives exactly one gift and receives exactly one; draws are saved atomically, can't be regenerated or changed without an explicit reset; participants are locked after the draw.

## Sealed Santa (private draws, emailed links)

A second, separate section of the app, reachable from **🔒 Sealed Santa** in the menu. Everything above keeps working unchanged.

| | Classic events | Sealed Santa |
|---|---|---|
| Who sees the full list of who got whom | the admin | **nobody** (not even the creator) |
| How participants get their link | admin copies/shares it | **emailed automatically**; the link is never shown in the app |
| When the draw happens | when the admin clicks Generate | when the event is created |
| Editing participants later | after a reset | not possible (create a new event) |

Flow: sign in → **Sealed Santa → New sealed event** → enter an event name plus each participant's name and email → **Draw names & send emails**. The names are drawn (same fair derangement algorithm), each participant receives an email with a unique link `/secret/<token>`, and opens it to reveal only their own person.

How privacy is enforced:

* The draw's result is stored **encrypted** (`sealed_receiver`, Active Record encryption). The only code that decrypts it is the participant's own reveal action. There is no page, JSON endpoint, export, or admin view that lists assignments, and the creator's event page shows only delivery/viewed status.
* The emailed links are never displayed or stored in readable form (only a SHA-256 digest is stored), so the creator cannot open anyone's link. "Email a new link" sends a fresh link to the participant's own address and invalidates the old one.
* Emails contain the link only, never the name of the person being gifted. Mailer logging is disabled so link bodies never reach the logs; request logs redact `/secret/<token>`.
* Everything is all-or-nothing: if any email cannot be sent, nothing is saved or drawn and the creator is told which address failed.
* Per-event database rules: unique names, unique emails, unique link digests, and a keyed hash of each receiver with a unique index so nobody is received twice.

Honest limits: the person who **runs the server** (database access + `SECRET_KEY_BASE`) could decrypt assignments with code; the app itself offers no way. A creator can type someone else's email address on purpose, which would send that person's link to a mailbox the creator controls: only add addresses you trust. Because the encrypted data is only readable with `SECRET_KEY_BASE`, back that value up (see Backups). Each address is emailed once per event creation or "new link" request, and event creation is rate limited (6 per hour per IP) to prevent abuse of your email quota.

## Email

Sealed Santa needs a way to send email. It is configured with environment variables; until configured, **production refuses to create sealed events** with a clear message.

| Variable | Purpose |
|---|---|
| `MAIL_DELIVERY` | `brevo` (HTTPS API) or `smtp` |
| `MAIL_FROM` | Sender, e.g. `Secret Santa <you@example.com>`. Must be an address your provider has verified |
| `BREVO_API_KEY` | (brevo) API key from your Brevo account |
| `SMTP_ADDRESS`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | (smtp) your provider's SMTP settings |

**On Render's free plan, use `brevo`:** free web services block outbound SMTP ports (25/465/587), but HTTPS to Brevo's API works. Brevo's free plan allows 300 emails a day and requires you to verify the sender address (without domain authentication, some mail providers may mark messages as spam or Brevo may replace the sender address; check Brevo's current rules). Paid Render instances can use SMTP on 465/587.

Setup with Brevo: create a free account → verify your sender email → create an API key (SMTP & API → API Keys) → set `MAIL_DELIVERY=brevo`, `BREVO_API_KEY=…`, `MAIL_FROM="Secret Santa <your-verified@address>"`.

Local testing without a real provider: run a catching SMTP server, e.g. `docker run -p 1025:1025 -p 8025:8025 axllent/mailpit`, start the app (development sends to `localhost:1025` by default) and read the emails at <http://localhost:8025>.

Links inside emails use `APP_HOST` (first host) or, on Render, `RENDER_EXTERNAL_HOSTNAME`. If you add a custom domain, put it first in `APP_HOST`.

## Stack and versions

| | Version |
|---|---|
| Ruby | **3.4.13** (`.ruby-version`) |
| Rails | **8.1.4.1** |
| PostgreSQL | 14+ (developed on 15) |
| Frontend | ERB, Hotwire (Turbo + Stimulus via importmap), Bootstrap 5.3 compiled with `dartsass-rails` (no Node needed) |
| Auth | Devise (lockable, rememberable) |
| Rate limiting | rack-attack |
| Tests | RSpec, FactoryBot, Capybara (rack_test) |

No background jobs are needed, so none are configured (no Solid Queue, no Redis). Classic events share links through WhatsApp/email buttons that open the admin's own apps; Sealed Santa sends its emails from the server (see [Email](#email)).

## Prerequisites

* Ruby 3.4.x with Bundler
* PostgreSQL running locally and a role that can create databases
* (Deployment) Docker, or a platform that builds Dockerfiles

## Installation

```bash
git clone <your repo> santa && cd santa
bundle install
bin/rails db:create db:migrate     # creates santa_development
bin/rails dartsass:build           # compiles the CSS (bin/dev does this automatically with --watch)
```

The default `config/database.yml` connects through the local PostgreSQL socket as your OS user. For a TCP connection export `DATABASE_URL=postgres://user:pass@localhost/santa_development`.

## Environment variables

| Variable | Where | Purpose |
|---|---|---|
| `DATABASE_URL` | production | PostgreSQL connection string |
| `SECRET_KEY_BASE` | production | Signs cookies **and** derives the keys that encrypt stored invitation tokens. Generate with `bin/rails secret`. Keep it stable (see "Token storage") |
| `APP_HOST` | production | Public host name(s), comma separated (e.g. `santa.example.com`). When set, requests for other hosts are rejected. On Render, `RENDER_EXTERNAL_HOSTNAME` is added automatically |
| `REGISTRATION_OPEN` | any | `false` closes admin sign-up (set after creating your account). Default `true` |
| `APP_TIME_ZONE` | any | Time zone for dates, default `UTC` |
| `RAILS_LOG_LEVEL` | production | default `info` |
| `RAILS_MAX_THREADS` | production | Puma threads / DB pool, default 3 |
| `MAIL_DELIVERY`, `MAIL_FROM`, `BREVO_API_KEY`, `SMTP_*` | production | Email for Sealed Santa, see [Email](#email) |
| `MAILER_FROM` | optional | Only used by Devise internals |

Production uses env vars only; there is no `master.key`/credentials file to manage.

## Running locally

```bash
bin/dev            # Rails on :3000 + Sass watcher
# or
bin/rails server
```

Open <http://localhost:3000>, click **Create an event**, register an admin, and follow the on-screen steps.

## Tests

```bash
bundle exec rspec                 # whole suite
bundle exec rspec spec/services   # just the assignment logic
bundle exec brakeman              # static security scan
bundle exec bundler-audit check   # known-vulnerable gems
bundle exec rubocop
```

The suite covers models, the derangement/assignment/reset services (including rollback and a real multi-threaded concurrency test), request specs for authentication, authorization (IDOR), invitation access, rate limiting, and system specs for the full admin and participant flows.

## Admin account setup

* **Through the UI:** open `/admin/register`. Afterwards set `REGISTRATION_OPEN=false` so strangers can't create accounts.
* **From the console / a shell:** `bin/rails admin:create EMAIL=you@example.com NAME="Your Name" PASSWORD="at-least-10-chars"`

Passwords must be 10+ characters. After 8 failed sign-ins an account locks for 30 minutes.

## Deployment (Render)

The repository includes a `Dockerfile` and a `render.yaml` Blueprint. Any platform that runs Docker plus PostgreSQL (Railway, Fly.io, a VPS) works the same way; only the env vars matter.

1. Push this project to GitHub/GitLab.
2. In Render: **New → Blueprint**, pick the repo. Render reads `render.yaml`, creates the web service and the PostgreSQL database, wires `DATABASE_URL`, and generates `SECRET_KEY_BASE`.
3. Wait for the first deploy. The container runs `bin/rails db:prepare` (creates/migrates the schema) on start, and Render uses `/up` as health check. `/health` additionally checks the database connection.
4. Open the `https://<name>.onrender.com` URL, register your admin account at `/admin/register`, then in the service's **Environment** tab set `REGISTRATION_OPEN=false`.
5. (Optional) Custom domain: add it under **Settings → Custom Domains**, then set `APP_HOST=santa.example.com,<name>.onrender.com`. HTTPS certificates are issued by Render.
6. Create your first event and share the links.

Notes:

* HTTPS is enforced (`force_ssl`, HSTS, secure cookies). The proxy's `X-Forwarded-Proto` is trusted (`assume_ssl`).
* Run **one** Puma process (the default; don't set `WEB_CONCURRENCY`). Rate-limit counters live in process memory.
* Free instances sleep when idle and the first request after a pause is slow. Tell friends or upgrade the plan before the big day.
* Logs go to stdout (Render's log viewer). Invitation tokens are redacted from Rails request logs; the hosting proxy's access logs may still contain request paths, so treat platform logs as sensitive.

### Run the container locally

```bash
docker build -t santa .
docker run --rm -p 3000:3000 \
  -e SECRET_KEY_BASE=$(openssl rand -hex 64) \
  -e DATABASE_URL=postgres://user:pass@host.docker.internal/santa \
  -e APP_HOST=localhost \
  santa
```

(`force_ssl` redirects plain HTTP to HTTPS in production mode; put a TLS-terminating proxy in front, or test through your hosting platform.)

## Backups

* Back up the PostgreSQL database; it holds everything. With Render, use a paid database plan that includes point-in-time recovery / daily backups, or schedule `pg_dump` yourself: `pg_dump "$DATABASE_URL" -Fc -f santa_$(date +%F).dump`, stored outside the platform.
* **Keep `SECRET_KEY_BASE` backed up too.** Without it the stored copies of invitation links can't be decrypted (admins would have to press "New link" for everyone).
* Free-tier databases on some platforms are time-limited and not backed up; check your plan's current terms.
* Restore test: `pg_restore --clean --no-owner -d <db> santa_YYYY-MM-DD.dump`.

## Security considerations

| Concern | What the app does |
|---|---|
| Who can see assignments | Only the event's admin (`/admin/events/:id/assignments`). Participant pages load only the participant's own record; the mapping never appears in participant HTML, JS, or any JSON/API |
| Invitation links | 192-bit random tokens (`SecureRandom`). The database stores a SHA-256 digest for lookup plus an Active Record encrypted copy so the admin can re-copy links. IDs never appear in public URLs |
| Guessing | Wrong tokens are throttled per IP; 10 misses in 10 minutes ban that IP for 15 minutes. All token failures render the same 404 |
| IDOR | Every admin lookup starts from `current_user.events`; someone else's event id returns 404 |
| Authentication | Devise, bcrypt (12 stretches), 10+ char passwords, lockout, rate-limited login, no user enumeration (paranoid mode) |
| Sessions / CSRF | Rails encrypted cookies, `SameSite=Lax`, secure cookies via `force_ssl`, CSRF tokens on every write |
| Injection / XSS | Strong params everywhere, parameterised SQL, escaped ERB, strict CSP (`default-src 'none'`, nonces, no inline script/style) |
| Cache / leakage | `Cache-Control: no-store`, `X-Robots-Tag: noindex`, `Referrer-Policy: no-referrer` on invitation and admin pages; `robots.txt` disallows everything |
| Integrity | Draw runs in a transaction holding a row lock; unique indexes, a check constraint (`giver <> receiver`) and composite foreign keys (giver and receiver must belong to the assignment's event) back it up at the database level |

Known limits (by design / honest caveats):

* The admin can see every assignment. That is inherent to this app's rules.
* Anyone holding a participant's link can reveal that participant's result. Tell people to keep it private; use **New link** if one leaks.
* A database dump together with `SECRET_KEY_BASE` can reveal invitation links. A dump alone cannot.
* Rate limits are per process and per IP; people sharing one IP (e.g. an office) share the budget (60 link requests per minute).
* No password-reset email yet (email is only used for Sealed Santa invitations). Use `bin/rails admin:create` or the console to recover access.

## Database schema

```
users          email*, encrypted_password, name, role, failed_attempts, locked_at, unlock_token*, remember_created_at
events         user_id → users, name, status (0 draft | 1 assigned, CHECK), assignments_generated_at, expires_at
participants   event_id → events, name, email?, invitation_token_digest* (SHA-256),
               invitation_token_secret (encrypted), invitation_token_created_at, opened_at, assignment_viewed_at
               UNIQUE (event_id, lower(name)), UNIQUE (id, event_id)
assignments    event_id → events, giver_id, receiver_id
               UNIQUE (event_id, giver_id), UNIQUE (event_id, receiver_id), CHECK (giver_id <> receiver_id)
               FOREIGN KEY (giver_id, event_id)    → participants (id, event_id)
               FOREIGN KEY (receiver_id, event_id) → participants (id, event_id)
audit_events   event_id → events, user_id → users (nullify), action, metadata jsonb, created_at (append-only)
```

Why this shape: assignments are a separate table so the mapping is isolated from anything participant-facing; the two unique indexes guarantee a permutation; the check constraint blocks self-assignment; the composite foreign keys make cross-event links impossible. `opened_at` / `assignment_viewed_at` on participants feed the Pending / Opened / Viewed status.

### Token storage

You asked for hashed tokens; the digest is what lookups use. The extra encrypted copy exists only so the admin can copy links again later. If you'd rather store digests only, drop `invitation_token_secret` and the admin would have to use **New link** to obtain a link (shown once). The key is derived from `SECRET_KEY_BASE`.

## Assignment algorithm

`app/services/draw/derangement.rb`: a *derangement* is a permutation with no fixed point. The code draws a uniformly random permutation (Fisher–Yates with `SecureRandom`) and accepts it only if nobody maps to themselves. This is plain rejection sampling, so every valid derangement is **equally likely**. About 36.8 % of permutations qualify (50 % for two people), so it needs ~2.7 draws on average; the loop is capped at 10 000 attempts and fails loudly instead of returning a bad result.

`app/services/draw/assignment_generator.rb` wraps it in one transaction:

1. `SELECT … FOR UPDATE` on the event (serialises concurrent admins / double-clicks).
2. Abort unless the event is a draft with ≥ 2 participants.
3. Compute the derangement, re-verify (each giver once, each receiver once, no self-pairs).
4. Bulk-insert all assignments with `insert_all!`, set status `assigned`, write the audit event.

Any failure rolls everything back, so partial assignments can't exist. `Draw::AssignmentResetter` is the only way to undo a draw: it deletes assignments, clears viewed/opened tracking, returns the event to draft and records the reset. Invitation links stay the same.

## Project layout

```
app/models        User, Event, Participant, Assignment, AuditEvent
app/services/draw Derangement, AssignmentGenerator, AssignmentResetter, ParticipantImporter
app/controllers   admin/* (authenticated), invitations (public, token), errors, health
config/initializers rack_attack.rb, content_security_policy.rb, devise.rb, active_record_encryption.rb
docs/             IMPLEMENTATION_PLAN.md (design, routes, threat model)
```
