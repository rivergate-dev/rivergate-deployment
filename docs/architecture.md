# Deployment architecture

**Status:** The local Compose profile is implemented in this repository. Production deployment profiles remain future work.

## Runtime services

- **API:** stateless Go HTTP service; horizontally scalable.
- **Worker:** Go process for scheduled/async workflows; independently scaled and permissioned.
- **Dashboard:** static React assets served by a dedicated container or ingress/CDN, configured to the public API origin.
- **PostgreSQL:** durable primary database; managed/external preferred for production.
- **Redis:** required by current API/worker configuration for health and short-lived OIDC flow state; durable queue/cache/coordination features are future work.
- **Key provider:** the current provider is explicitly provisioned local key custody. External KMS/HSM adapters are future work.

The current application image builds the API, worker, and migration executables from the `rivergate` repository. Compose runs migrations as a one-shot service before API and worker startup. The CLI and Operator are built from their own repositories and are not part of the application image.

## Docker Compose profiles

The local Compose profile in `compose.yaml` runs API, worker, dashboard, PostgreSQL, and Redis with named volumes, health checks, a private network, loopback-bound host ports, non-root app containers, and an explicit local credential/key bootstrap. It uses the sibling `rivergate` application and dashboard source. It is for development and is not an HA or production profile. An external-dependency profile, production TLS guidance, and a checked-in `.env.example` remain future work.

The local key provider uses a separately mounted protected root-key directory shared only with API/worker identities; it is not mounted into PostgreSQL, Redis, the dashboard, or the Operator. External KMS/HSM may be added through a validated provider adapter. Production deployment guidance must cover TLS termination, backups and restores, firewalling, pinned images, upgrades, and recovery before it is treated as supported.

## Helm/Kubernetes

The `rivergate-helm` repository now contains an initial application chart for the API, worker, migration job, and authenticated dashboard, separate from the Operator chart. Chart lint/render passed on 2026-12-05; a live cluster install/upgrade/recovery smoke remains open before it is supported. The chart uses separate service accounts, prepares owner-only root-key files in memory-backed volumes for API/worker only, and does not deploy PostgreSQL or Redis.

PostgreSQL and Redis may be external or bundled as optional dependencies. Values must make each dependency independently configurable. For production HA, external managed databases are recommended; bundled subcharts are an operational convenience, not an implicit production architecture. NetworkPolicy restricts API/worker to required endpoints. Ingress TLS and internal TLS configuration are explicit.

Use Kubernetes Secret, external-secrets mechanism, CSI driver, workload identity, or KMS integration to supply sensitive configuration. For the initial local key provider, mount versioned root-key files read-only to API and worker pods only, with restrictive permissions and deployment-managed access. If Kubernetes Secrets carry root-key files, require encryption at rest for etcd and tightly restricted read permissions; prefer an external secret/CSI mechanism where available. Do not place key material in plain Helm values, rendered ConfigMaps, image layers, or Git. Avoid chart hooks that permanently mutate data before application readiness. Upgrade docs describe CRD/schema/app ordering and rollback boundaries.

## High availability

Stateless API replicas share PostgreSQL, Redis and key-provider access. Worker consumers use distributed leases and idempotent state transitions. Configure connection pool max across all replicas and preserve headroom. PostgreSQL primary failover and Redis failover semantics must be tested for the selected service. API may temporarily return dependency errors during failover; do not acknowledge secrets/jobs whose durable state is uncertain.

Use readiness to keep unconfigured/unhealthy replicas out of service, liveness to detect stuck processes, and startup probes for migrations/config/key-provider initialization where required. Avoid readiness checks that cause cascading restarts for transient dependency outages. Termination grace period must cover request drain and job release.

## Secure configuration and bootstrap

Bootstrap is an explicit one-time operation that creates a local system administrator and writes a generated initial password to an owner-only file. The administrator must change it before performing setup work, then configures Keycloak through Rivergate and verifies that an OIDC identity receives system-admin access. No default credential ships in any deployment. Disable local password login for normal use after that verification; retain recovery capability only for explicit out-of-band activation (15-minute default, one-hour maximum), with durable audit records for activation, use and deactivation. An OIDC outage must not activate it automatically. Alert delivery is not implemented. Do not grant this account tenant secret permissions by virtue of its system-admin role. Configuration is schema-validated and reports field names without values. OIDC client secrets are encrypted through the configured key provider at rest; root key material remains outside PostgreSQL and Redis. Key recovery material is backed up independently of PostgreSQL.

## Images and release process

Use minimal distroless/non-root runtime images where practical, multi-stage reproducible builds, pinned base images, SBOM, vulnerability review, provenance and signed releases. Pin deployment images by version/digest. CI verifies chart rendering, migration compatibility, container health and upgrade/rollback procedure. Do not claim production readiness from a successful image build alone.
