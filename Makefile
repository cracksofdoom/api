# SMQR Pay API. Run from this folder: `make` or `make help` lists everything.
# Written for the GNU Make 3.81 that ships with macOS: no .ONESHELL, .RECIPEPREFIX or != here.

NPM ?= npm
NPX ?= npx
DOCKER_COMPOSE ?= docker compose

ENV_FILE ?= .env
PORT ?= 8080
API_URL ?= http://localhost:$(PORT)
IMAGE ?= smqr-api

# Recipient for make sms: make sms to=0772123456 msg="hello"
to ?=
msg ?=

# Reads one KEY from .env (empty when absent). Used to pick the worker and the test database.
env_value = $$(grep -E '^$(1)=' "$(ENV_FILE)" 2>/dev/null | tail -1 | cut -d= -f2-)

.DEFAULT_GOAL := help
.PHONY: help setup deps info env dev api worker build start start-worker migrate seed seed-demo keygen \
        test test-unit test-lib test-all typecheck check health sms clean reset \
        services services-stop services-status docker-build docker-up docker-down docker-logs docker-ps

help:
	@echo "SMQR Pay API"
	@echo ""
	@echo "Setup"
	@echo "  make setup           One-time Mac setup: Postgres, Redis, .env, migrations, demo data"
	@echo "  make deps            Install npm packages (API and the @smqr/core library)"
	@echo "  make info            Show settings read from $(ENV_FILE)"
	@echo ""
	@echo "Run"
	@echo "  make dev             API with reload, plus the job worker when a real payment provider is set"
	@echo "  make api             API only, with reload"
	@echo "  make worker          Job worker only (SMS, push, payouts). Not used with PAYMENT_PROVIDER=fake"
	@echo "  make migrate         Apply database migrations"
	@echo "  make seed            Add demo users and merchants (development only)"
	@echo "  make seed-demo       Add shops, customers, stickers and 45 days of payments for the portal"
	@echo "  make keygen          Print fresh secrets for .env"
	@echo "  make sms to=07...    Send one test SMS through the configured provider"
	@echo "  make health          Check $(API_URL)/readyz"
	@echo ""
	@echo "Build and test"
	@echo "  make build           Compile the library and the API to dist/"
	@echo "  make start           Run the compiled API (after make build)"
	@echo "  make start-worker    Run the compiled worker (after make build)"
	@echo "  make test            API tests (uses the smqr_test database from your .env)"
	@echo "  make test-unit       API tests that need no database (EgoSMS, MarzPay adapter)"
	@echo "  make test-lib        @smqr/core tests, including the published test vectors"
	@echo "  make typecheck       TypeScript checks for the library and the API"
	@echo "  make check           typecheck, test-lib and test"
	@echo ""
	@echo "Local services (Homebrew)"
	@echo "  make services        Start Postgres 16 and Redis"
	@echo "  make services-stop   Stop them"
	@echo "  make services-status Show whether they are running"
	@echo ""
	@echo "Docker (see docs/DEPLOY.md)"
	@echo "  make docker-build    Build the $(IMAGE) image"
	@echo "  make docker-up       Postgres, Redis, API, worker and nginx. Needs POSTGRES_PASSWORD"
	@echo "  make docker-down     Stop the stack (data volumes are kept)"
	@echo "  make docker-logs     Follow API and worker logs"
	@echo ""
	@echo "  make clean           Remove build output"
	@echo "  make reset           Reinstall npm packages from the lockfile"

# ---------- setup ----------

setup:
	./scripts/setup-mac.sh

deps:
	$(NPM) ci

info:
	@echo "Env file:         $(ENV_FILE) $$(test -f "$(ENV_FILE)" && echo '(present)' || echo '(missing: run make setup)')"
	@echo "API URL:          $(API_URL)"
	@echo "Payment provider: $(call env_value,PAYMENT_PROVIDER)"
	@echo "SMS provider:     $(call env_value,SMS_PROVIDER)"
	@echo "CORS origins:     $(call env_value,CORS_ORIGINS)"

env:
	@test -f "$(ENV_FILE)" || { echo "$(ENV_FILE) not found. Run make setup, or copy .env.example and fill it in"; exit 1; }

# ---------- run ----------

api: env
	$(NPX) tsx watch --env-file=$(ENV_FILE) src/server.ts

worker: env
	$(NPX) tsx watch --env-file=$(ENV_FILE) src/worker.ts

# With PAYMENT_PROVIDER=fake the API runs jobs in-process and the separate worker refuses to start,
# so it is only added for a real provider. Its jobs include sign-in SMS: without it no code is sent.
dev: env
	@provider="$(call env_value,PAYMENT_PROVIDER)"; \
	if [ -z "$$provider" ] || [ "$$provider" = "fake" ]; then \
		echo "PAYMENT_PROVIDER=$${provider:-fake}: API with its in-process worker"; \
		$(MAKE) --no-print-directory api; \
	else \
		echo "PAYMENT_PROVIDER=$$provider: API and worker (Ctrl-C stops both)"; \
		$(MAKE) --no-print-directory -j2 api worker; \
	fi

migrate: env
	$(NPX) tsx --env-file=$(ENV_FILE) src/db/migrate.ts

seed: env
	$(NPX) tsx --env-file=$(ENV_FILE) src/scripts/seed.ts

seed-demo: seed
	$(NPX) tsx --env-file=$(ENV_FILE) src/scripts/seed-demo.ts

keygen:
	@$(NPX) tsx src/scripts/keygen.ts

sms: env
	@test -n "$(to)" || { echo "Usage: make sms to=0772123456 [msg=\"text\"]"; exit 1; }
	$(NPX) tsx --env-file=$(ENV_FILE) src/scripts/sms-test.ts "$(to)" $(if $(msg),"$(msg)")

health:
	@curl -fsS "$(API_URL)/readyz" && echo "" || { echo "API not ready at $(API_URL). Is make dev running?"; exit 1; }

# ---------- build and test ----------

build:
	$(NPM) run build

start: env
	@test -f dist/server.js || { echo "No build found. Run make build first"; exit 1; }
	node --env-file=$(ENV_FILE) dist/server.js

start-worker: env
	@test -f dist/worker.js || { echo "No build found. Run make build first"; exit 1; }
	node --env-file=$(ENV_FILE) dist/worker.js

# The tests drop and recreate the schema of their database, so they use smqr_test, never smqr.
# Default: DATABASE_URL from .env with the database name swapped. Override with TEST_DATABASE_URL=...
test: env
	@url="$${TEST_DATABASE_URL:-$(call env_value,DATABASE_URL)}"; \
	test -n "$$url" || { echo "DATABASE_URL missing from $(ENV_FILE)"; exit 1; }; \
	if [ -z "$$TEST_DATABASE_URL" ]; then url="$${url%/*}/smqr_test"; fi; \
	case "$$url" in */smqr) echo "Refusing to run tests against the main smqr database"; exit 1;; esac; \
	TEST_DATABASE_URL="$$url" $(NPX) vitest run

test-unit:
	$(NPX) vitest run test/egosms.test.ts test/marzpay.test.ts

test-lib:
	$(NPM) run test:lib

test-all: test-lib test

typecheck:
	$(NPM) run typecheck

check: typecheck test-lib test

clean:
	rm -rf dist packages/smqr/dist coverage

reset:
	rm -rf node_modules packages/smqr/node_modules
	$(NPM) ci

# ---------- local services ----------

services:
	brew services start postgresql@16
	brew services start redis

services-stop:
	brew services stop postgresql@16
	brew services stop redis

services-status:
	@brew services list | grep -E '^(Name|postgresql@16|redis) ' || true

# ---------- docker ----------

docker-build:
	docker build -t $(IMAGE) .

docker-up:
	@test -f deploy/certs/fullchain.pem || { echo "No certificate in deploy/certs/. See docs/DEPLOY.md"; exit 1; }
	$(DOCKER_COMPOSE) up --build -d
	@echo "Stack is starting behind nginx on https://localhost. Logs: make docker-logs"

docker-down:
	$(DOCKER_COMPOSE) down

docker-logs:
	$(DOCKER_COMPOSE) logs -f api worker

docker-ps:
	$(DOCKER_COMPOSE) ps
