# Deploying the API

The API ships as one Docker image (`Dockerfile`). The same image runs two processes:

| Process | Command | Notes |
|---|---|---|
| API | `node dist/server.js` (default) | Listens on 8080. Set `MIGRATE_ON_START=true` on one instance, or run migrations as a release step. |
| Worker | `node dist/worker.js` | Required with any real payment provider: it sends SMS and push, processes webhooks, reconciles open payments and runs payouts. |

Both need PostgreSQL 15+ and Redis 7.

## Single server with Docker Compose

`docker-compose.yml` runs PostgreSQL, Redis, the API, the worker and an nginx TLS front end.

1. Copy `.env.example` to `.env` and fill it in for production (see the checklist below). `make keygen` prints fresh secrets.
2. Put a certificate in `deploy/certs/` as `fullchain.pem` and `privkey.pem` (git-ignored). For example with certbot: `certbot certonly --standalone -d api.example.com`, then copy the two files from `/etc/letsencrypt/live/api.example.com/`.
3. Start it:

   ```sh
   export POSTGRES_PASSWORD=$(openssl rand -hex 24)   # keep it: the database volume is created with it
   make docker-up
   make docker-logs
   ```

nginx (`deploy/nginx/smqr.conf`) accepts TLS 1.2 and 1.3 only, sets HSTS, caps request bodies at 16 KB and proxies to the API. Compose overrides `DATABASE_URL` and `REDIS_URL` from `.env` to point at its own containers.

## Managed hosting

Any host that runs a container works (Fly.io, Render, Railway, ECS, Cloud Run with a separate worker service):

- Build with `docker build -t smqr-api .` from this folder.
- Run the image twice: once as the web service (port 8080), once as the worker with the command `node dist/worker.js`.
- Give both the same environment. Set `TRUST_PROXY=true` behind the host's load balancer.
- Use the host's managed PostgreSQL and Redis.

## Production checklist

The API refuses to start in production with the fake provider, console SMS or a signing key outside a KMS. Before real money:

- `NODE_ENV=production`
- `PAYMENT_PROVIDER=marzpay` with the three `MARZPAY_*` values (see `MARZPAY-SETUP.md`)
- `SMS_PROVIDER=egosms` with its credentials
- `PUBLIC_BASE_URL` set to the public https URL, so payment callbacks reach the API
- Signing key held in a KMS (see `src/security/signer.ts`)
- `CORS_ORIGINS` set to the website's https origin, for the admin portal
- Backups for the PostgreSQL volume
- The open items in `SECURITY.md` under "Still to do before real money"

## The clients

- The mobile release build pins two public keys of this API's certificate. Renewing the certificate with a new key needs an app update first: see `docs/DEPLOY.md` in smqr-mobile.
- The website is static and deploys separately. The admin portal calls this API at the URL it was built with (`VITE_API_URL`).
