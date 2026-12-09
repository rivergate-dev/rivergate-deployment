# Local development

Phase 1 provides the API/worker process shells, PostgreSQL and Redis connectivity, versioned SQL migration runner, health routes, and dashboard foundation. Phase 2's crypto, audit, key hierarchy, sessions, tenant authorization, local password bootstrap, encrypted administrator-configured OIDC and bounded recovery are implemented; the revised authentication paths still need manual exercise and independent review. Phase 3's organization/project/environment lifecycle, scoped policies and encrypted secret versions were reported passing tests, lint, build and Compose checks. Phase 4 adds the OpenAPI contract, user-bound API token flow, Go SDK, CLI and [developer guide](../../../rivergate/docs/api/developer-guide.md). Manual verification remains pending. Phase 5 adds the API-backed dashboard and platform administration; developer-reported checks passed, while manual workflow review remains open. The developer reported Phase 6 automated checks passing on 2026-12-04; manual root/org rotation, static-secret scheduling, PostgreSQL target, worker-restart and recovery exercises remain open. See the [Phase 5 dashboard smoke guide](../../../rivergate/docs/operations/phase-5-dashboard-smoke.md), [Phase 6 project-key rotation guide](../../../rivergate/docs/operations/phase-6-project-key-rotation.md), [PostgreSQL dynamic credential provider guide](../../../rivergate/docs/operations/postgres-dynamic-credential-provider.md), and [key hierarchy rotation guide](../../../rivergate/docs/operations/key-hierarchy-rotation.md).

## Prerequisites

- Go 1.27 or newer in the 1.27 release line.
- Node.js 26 and npm.
- Docker Engine with Docker Compose v2 or newer.
- OpenSSL for local-only random credential generation.

## Start the local stack

```sh
# Only for a fresh checkout without .env or .dev/secrets:
make dev-init
make up
```

`dev-init` creates random PostgreSQL and Redis credentials under `.dev/secrets`. For local development, `make up` creates a versioned AES-256 root key in `.dev/secrets/root-keys` and a separate Ed25519 audit checkpoint signing key if they do not exist. The root-key directory is mounted read-only into API and worker containers; the audit private key is mounted only into the worker. Secret and key values are never printed. `.dev/secrets` is git-ignored. These generated files are for local Compose only. The stack binds published ports to loopback. Back up root-key versions and audit signing keys separately from PostgreSQL data. A missing or mismatched root key prevents key unwrap; losing the signer private key prevents future signatures under that key, while losing its public key prevents independent checkpoint verification.

Open the dashboard at `http://127.0.0.1:5173` and the API liveness endpoint at `http://127.0.0.1:8080/health/live`. Readiness at `/health/ready` checks PostgreSQL and Redis. The migration service runs before API and worker startup. The worker runs signed audit checkpoints and polls PostgreSQL for project/root/organization key rotation, dynamic lease expiry/revocation, and due static-secret replacement requests; its health endpoint reports dependency readiness.

Stop with `make down`. Named database volumes persist across restarts. To reset local data, stop Compose and remove the named volumes explicitly. Removing `.dev/secrets` does not remove database state; never regenerate local credentials or root keys while retaining a data volume unless credentials are rotated and encrypted key records have been recovered/rewrapped. Do not replace an existing audit signing key casually: preserve old public keys for verification and follow the documented key rotation/recovery procedure before changing it.

## Run checks

```sh
make -C ../rivergate test
make -C ../rivergate lint
make -C ../rivergate build
```

Dependency integration checks are opt-in. Use a unique Compose project and ports so the checks get disposable volumes instead of your regular development database:

```sh
cd ../rivergate
COMPOSE_PROJECT_NAME=rivergate-integration \
POSTGRES_PORT=55432 REDIS_PORT=56379 \
make test-integration INTEGRATION_DATABASE_PORT=55432 INTEGRATION_REDIS_PORT=56379

# After the run, from rivergate-deployment:
docker compose -p rivergate-integration -f compose.yaml down --volumes --remove-orphans
```

The integration target starts PostgreSQL and Redis on the selected ports and disables Go's test-result cache. It checks audit append/hash-chain verification, append-only triggers, signed checkpoint creation, tenant identity authorization, key hierarchy and project-key rewrap, dynamic credentials, and static schedule due-request creation/duplicate suppression/audit integrity. Root rotation, full scheduled-secret replacement workflow, worker restart recovery, external checkpoint export, WORM retention, and production database privilege separation still need explicit verification.

Phase 2 identity integration coverage exercises synthetic OIDC identity/session persistence, organization ownership, role assignment, default-deny secret-value decisions, and audit-chain verification. It does not contact an identity provider. The legacy bootstrap-claim behavior has been retired; the replacement local bootstrap and Keycloak flow need dedicated tests and a disposable operational smoke before sign-off.

Phase 8 provides low-cardinality deployment metrics and organization-scoped OSIRIS history for ANUBIS and HORUS. Prometheus-compatible endpoints bind privately. Set `OTEL_EXPORTER_OTLP_ENDPOINT` or per-signal OTLP endpoints to export logs, metrics and sampled traces. Each organization's OSIRIS dashboard reports its operation outcomes, API timing, certificate lifecycle, expiry timeline and current alerts; system administrators have a separate platform health and recovery workspace. Compose generates a local platform backup key and stores encrypted recovery files under `.dev/platform-backups`; these local files are for development and are not an off-site copy. Tenant request history is retained for 90 days; audit history follows the audit policy. See the [Phase 8 observability guide](phase-8-observability.md) and the core [platform recovery guide](../../../rivergate/docs/operations/platform-recovery.md).

## Configuration

`RIVERGATE_CONFIG_FILE` optionally points to a validated JSON configuration file. Environment variables override file values. The example is [`config.example.json`](../../../rivergate/config.example.json). Database and Redis passwords are supplied through protected files, never inline values. In production, database TLS must use `verify-ca` or `verify-full`; disable TLS only in an explicitly isolated development/test setup.

The application does not run migrations at startup. Use `cd ../rivergate && go run ./cmd/migrate` with the database settings before starting the API or worker outside Compose. API and worker require `ROOT_KEY_DIR`; initialize a local ring with `make -C ../rivergate root-keygen` or `cd ../rivergate && go run ./cmd/root-keygen --key-dir ../rivergate-deployment/.dev/secrets/root-keys --version 1 --activate`. The generator refuses to overwrite key versions. A worker also requires `AUDIT_SIGNING_KEY_FILE`; configure `AUDIT_CHECKPOINT_INTERVAL` as a Go duration (default `5m`). Create a local signing key with `make -C ../rivergate audit-keygen` or `cd ../rivergate && go run ./cmd/audit-keygen --key-file ../rivergate-deployment/.dev/secrets/audit_signing_key`.

### Authentication setup status

The intended setup is: create the initial local administrator and one-time initial password; force a password change; configure Keycloak from Rivergate; verify an OIDC identity receives system-admin access; then disable normal local password login. OIDC is the normal sign-in path. Local recovery requires explicit out-of-band activation and expires automatically; an OIDC outage does not enable it. Rivergate explicitly maps each exact `(issuer, subject)` identity to organizations and roles. See [ADR-0008](../../../rivergate/docs/decisions/0008-human-authentication.md), the [product roadmap](../../../rivergate/docs/product-roadmap.md) and the [local Keycloak preparation guide](../../../rivergate/docs/operations/local-oidc.md).

The bootstrap and recovery commands are `make bootstrap-admin`, `make recovery-activate` and `make recovery-deactivate`. Recovery defaults to 15 minutes and cannot exceed one hour. OIDC provider configuration and identity grants use the HTTP API documented in [OpenAPI](../../../rivergate/api/openapi.yaml); they are no longer startup settings. See the [manual bootstrap and Keycloak smoke guide](../../../rivergate/docs/operations/local-oidc.md). Test results and independent review are pending.
