# SMQR Pay API

The server side of SMQR Pay: QR merchant payments that resist phishing. Every payment QR is signed with Ed25519 (SMQR profile E, inside a standard EMVCo merchant QR). This API signs codes, resolves them to a verified shop profile, takes payments through MarzPay (MTN MoMo and Airtel Money), keeps a double-entry ledger, sends sign-in codes and alerts, and serves the admin portal.

Undergraduate thesis project, Makerere University, group CS22-3. Supervisor: Dr. Rose Nakibuule.

SMQR Pay is three repositories:

| Repository | What it is |
|---|---|
| **smqr-api** (this one) | Node.js 22 + TypeScript API (Fastify, PostgreSQL, Redis, BullMQ), and the canonical `@smqr/core` library |
| smqr-mobile | React Native CLI app for customers and merchants |
| smqr-website | Static website, docs and the admin portal |

## What is here

| Path | What it is |
|---|---|
| `src/` | The API: signing, codes, payments, ledger, MarzPay adapter, webhooks, payouts, USSD, fraud reports, admin routes |
| `src/worker.ts` | The job worker (BullMQ): SMS, push, webhook processing, reconciliation, payouts |
| `test/` | Integration tests on real PostgreSQL and Redis, including the thesis attack scenarios |
| `packages/smqr/` | `@smqr/core`: build and verify SMQR codes. An npm workspace of this repo; the app and website carry copies (see its README) |
| `Dockerfile`, `docker-compose.yml`, `deploy/` | Container image, full stack, nginx TLS front end |
| `docs/` | Architecture, security, testing report, decisions, MarzPay setup, Mac setup, deployment |

## Run it locally

Needs Node 22, PostgreSQL 15+ and Redis 7 (or Docker). On a Mac:

```sh
make setup     # once: Postgres, Redis, databases, npm ci, .env with fresh secrets, migrations, demo data
make dev       # API on http://localhost:8080 (plus the worker when a real payment provider is set)
make health
```

`make` lists every command. Details and demo logins: `docs/MAC-SETUP.md`.

By hand:

```sh
npm ci
npm run build:lib                      # compile @smqr/core
cp .env.example .env
npm run keygen >> .env                 # fresh dev secrets, never commit
# edit DATABASE_URL / REDIS_URL in .env
npm run migrate
npm run seed                           # admin, two demo merchants
npm run seed:demo                      # optional: more shops, stickers and 45 days of payments
npm run dev                            # PAYMENT_PROVIDER=fake runs a simulator
```

Sign-in codes print in the API log while `SMS_PROVIDER=console`. For real SMS set `SMS_PROVIDER=egosms` with `SMS_USERNAME`, `SMS_PASSWORD` and `SMS_SENDER_ID`, and check it with `make sms to=0772123456`.

The admin portal (smqr-website) needs its origin allowed: `CORS_ORIGINS=http://localhost:5173,http://localhost:4173` in `.env` for development.

## Tests

```sh
make test-lib   # @smqr/core: 19 tests, including the published test vectors
make test       # API: 86 tests on the smqr_test database (never the main one)
make test-unit  # the API tests that need no database
```

The API tests include the thesis attack scenarios T1 to T7 and T10 to T12. See `docs/TESTING.md`.

## Deploy

One Docker image runs both the API and the worker. `make docker-up` starts PostgreSQL, Redis, the API, the worker and nginx (TLS 1.2 and 1.3 only). Managed hosting and the production checklist: `docs/DEPLOY.md`.

## Switching to MarzPay

Set `PAYMENT_PROVIDER=marzpay` and the three `MARZPAY_*` values. Steps in `docs/MARZPAY-SETUP.md`.

## Changing @smqr/core

Edit `packages/smqr/src`, run `make test-lib`, then refresh the copies in the other repositories: `npm run sync-smqr` in smqr-mobile and `npm run sync-verifier` in smqr-website.

## Security rules for this repo

- No secret ever goes in git. `.env` and `deploy/certs/` are ignored, CI runs gitleaks.
- Production refuses to start with the fake provider, console SMS, or a signing key outside a KMS.
- Report a vulnerability privately to the project owner, not in an issue.
