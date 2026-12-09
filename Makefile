.PHONY: help dev-init platform-backup-init up down logs bootstrap-admin config

help:
	@printf '%s\n' \
	  'make dev-init       Create ignored local development credentials' \
	  'make platform-backup-init Create an ignored local platform backup key and directory' \
	  'make up             Start PostgreSQL, Redis, Rivergate API/worker and dashboard' \
	  'make down           Stop the local stack' \
	  'make logs           Follow stack logs' \
	  'make bootstrap-admin Create the one-time local administrator' \
	  'make config         Validate the Compose configuration'

dev-init:
	@./scripts/dev-init.sh

platform-backup-init:
	@./scripts/platform-backup-init.sh

up:
	@test -f .env || $(MAKE) dev-init
	@test -f .dev/secrets/root-keys/active || $(MAKE) -C ../rivergate root-keygen
	@test -f .dev/secrets/audit_signing_key || $(MAKE) -C ../rivergate audit-keygen
	@$(MAKE) platform-backup-init
	docker compose up --build -d

down:
	docker compose down

logs:
	docker compose logs -f --tail=100

bootstrap-admin:
	$(MAKE) -C ../rivergate bootstrap-admin

config:
	docker compose config --quiet
