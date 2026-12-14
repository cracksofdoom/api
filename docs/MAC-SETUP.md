# Run the SMQR Pay API on a Mac

Tested commands for macOS on Apple Silicon. Run them from this repository's folder.

## 1. API, PostgreSQL and Redis

You need Homebrew (https://brew.sh) and Node 22 or newer (`nvm install 22 && nvm use 22`).

```sh
make setup
```

The script (`scripts/setup-mac.sh`) installs PostgreSQL 16 and Redis, creates the `smqr` and `smqr_test` databases, runs `npm ci`, writes `.env` with fresh secrets, runs the migrations and adds demo data. Run it again any time: it skips what is done.

Start the API and leave the terminal open:

```sh
make dev
```

Check it in another terminal: `make health` should print `{"ok":true}`.

Demo logins (the sign-in code prints in the API terminal, because SMS goes to the console in dev):
- Merchant "Kato General Store": 0772000123
- Look-alike merchant "Kato Genaral Store": 0752000999
- Admin: 0700000001
- Any other Uganda number signs in as a new customer.

Run the tests: `make test` (API, on the `smqr_test` database) and `make test-lib` (the @smqr/core library).

## 2. Use MarzPay instead of the simulator

Edit `.env`:

```
PAYMENT_PROVIDER=marzpay
MARZPAY_API_KEY=your key
MARZPAY_API_SECRET=your secret
MARZPAY_WEBHOOK_SECRET=            # optional, leave empty if you have none
```

`make dev` now starts the API and the worker together.

Your laptop has no public URL, so MarzPay cannot send webhooks to it. That is fine: the worker asks MarzPay for the status of each open payment every 30 seconds and credits it once MarzPay says completed. To receive webhooks too, run a tunnel such as `cloudflared tunnel --url http://localhost:8080` and set `PUBLIC_BASE_URL` to the tunnel URL. MarzPay rejects a `localhost` callback URL.

## 3. Real SMS

Set `SMS_PROVIDER=egosms` with `SMS_USERNAME`, `SMS_PASSWORD` and `SMS_SENDER_ID`, then send one test message: `make sms to=0772123456`.

## 4. The clients

- Mobile app: the smqr-mobile repository. The debug app expects this API on port 8080.
- Website and admin portal: the smqr-website repository. For the portal, add its dev origins to `.env`: `CORS_ORIGINS=http://localhost:5173,http://localhost:4173`.

## Common problems

| Problem | Fix |
|---|---|
| `role "smqr" does not exist` | Run `make setup` again |
| Port 5432 in use by another Postgres (Postgres.app, Docker) | Stop it, or change the port in `DATABASE_URL` |
| `Cannot find module '@smqr/core'` | `npm ci`, then `npm run build:lib` |
| Sign-in code never arrives with a real provider | The worker sends SMS: use `make dev`, which starts it, or run `make worker` |
