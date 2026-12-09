# Phase 8: OSIRIS organization observability

**Status:** The developer reported the automated test, integration, lint, build and Compose configuration checks passing on 2026-12-04. The local Compose telemetry and dashboard checks below remain to be run before marking Phase 8 operationally verified.

## Signals provided

- API and worker HTTP request metrics and sampled OpenTelemetry spans.
- PostgreSQL query operation counts/durations and connection-pool statistics.
- Redis bounded command counts/durations and connection-pool statistics.
- Worker job outcomes and duration for key rotation, hierarchy rotation, scheduled secret replacement, lease expiry/revocation and audit checkpoint work.
- Organization-specific ANUBIS and HORUS operation outcomes, API latency and throughput, certificate authority health, expiry timeline, usage trend and alerts in each organization's OSIRIS dashboard.
- Shared API, worker, PostgreSQL and Redis availability, clearly labeled as deployment-wide service health.
- Structured stdout logs, with optional OTLP/HTTP log export using a safe attribute allowlist.
- Prometheus-compatible `/metrics` and optional OTLP/HTTP logs, metrics and traces.

ANUBIS audit remains the durable source for organization operation history. Tenant request projections retain bounded route, module, status, duration and trace ID for 90 days; they omit actor and resource IDs. Prometheus metrics never use organization IDs as labels. Successful authorized request spans carry an organization attribute; any collector or trace backend must enforce organization-scoped reads before traces are shared. No telemetry includes secret values, credentials, SQL text/arguments, Redis keys/values or request bodies.

## Verification commands

Run from this deployment repository when ready:

```sh
make -C ../rivergate tidy
make -C ../rivergate test
make -C ../rivergate test-integration
make -C ../rivergate lint
make -C ../rivergate build
make config
```

## Local Compose smoke

Start the stack and check service health:

```sh
make up
curl -fsS http://127.0.0.1:8080/health/live
curl -fsS http://127.0.0.1:8080/health/ready
docker compose ps
```

Scrape endpoints are intentionally not published on the host. Inspect the actual API and worker metrics inside the containers:

```sh
docker compose exec api wget -qO- http://127.0.0.1:9464/metrics | grep -E 'rivergate_(http_|postgres_|redis_|dependency_up|pool_|rotation_)'
docker compose exec worker wget -qO- http://127.0.0.1:9464/metrics | grep -E 'rivergate_(http_|postgres_|redis_|worker_|pool_|rotation_)'
```

Create or select a test organization, sign in as a member with owner, admin, auditor or operator access, and open **OSIRIS · Observability**. Make authorized ANUBIS and HORUS requests and confirm only that organization's operation counts, route history and latency change. Query `/api/v1/organizations/{organization}/osiris/overview` for the selected organization, then try a different organization without `observability.read` and confirm the API denies access. Confirm events do not include secret values, actor IDs or resource IDs. Verify shared dependency status is labeled deployment-wide. System administrators can separately open **Platform health and recovery** for process health and platform backup controls.

Organization OSIRIS alerts include recent ANUBIS/HORUS failures, certificates expiring within 30 days and unavailable shared dependencies. Platform operators can separately inspect deployment counters and pools; Prometheus rule examples cover API errors, pools, worker failures and pending revocations. Use disposable local data for failure exercises.

## Prometheus-compatible scraping

Rivergate Compose exposes the API and worker metrics listeners only on the internal `rivergate` network at `api:9464` and `worker:9464`. A Prometheus service attached to that network can use these scrape targets:

```yaml
scrape_configs:
  - job_name: rivergate-api
    metrics_path: /metrics
    static_configs:
      - targets: [api:9464]
  - job_name: rivergate-worker
    metrics_path: /metrics
    static_configs:
      - targets: [worker:9464]
```

Ready-to-mount scrape and alert-rule examples are in `deployments/observability/prometheus.yml` and `deployments/observability/rivergate-alerts.yml`. The rules cover elevated API 5xx rates, PostgreSQL pool pressure, Redis pool timeouts, worker job failures and pending credential revocations. Prometheus evaluates them; configure Alertmanager separately if notifications are required.

For non-Compose deployments, set `METRICS_ADDR` and `WORKER_METRICS_ADDR` to private listener addresses and restrict them to approved collectors. The endpoints have no authentication.

## OpenTelemetry Collector export

Rivergate can export OTLP/HTTP to a collector reachable from both containers. The shared endpoint enables all three signals by default:

```sh
OTEL_EXPORTER_OTLP_ENDPOINT=http://otel-collector:4318 make up
```

Alternatively, configure per-signal endpoints and selectors with `OTEL_EXPORTER_OTLP_LOGS_ENDPOINT`, `OTEL_EXPORTER_OTLP_METRICS_ENDPOINT`, `OTEL_EXPORTER_OTLP_TRACES_ENDPOINT` and `OTEL_LOGS_EXPORTER`, `OTEL_METRICS_EXPORTER`, `OTEL_TRACES_EXPORTER`. Compose forwards the standard common and per-signal endpoint/header variables. Use deployment-managed secrets and TLS for authenticated production collectors; do not put collector credentials in shell history, source control or broadly readable Compose configuration.

When no collector is configured, Prometheus scraping and structured stdout logs remain available. Exporter setup or delivery failures do not block Rivergate service operations. OSIRIS reports exporter configuration, not remote collector health. Never give browser code shared collector credentials.

## Supported interfaces and limits

Supported integrations are Prometheus-compatible scraping, OTLP/HTTP Collector export, and structured stdout log collection. Rivergate does not bundle an external log/trace backend, Grafana, Alertmanager, alert acknowledgement or notification delivery. The native OSIRIS request projection is retained for 90 days; audit events follow the audit retention policy. Operator reconciliation telemetry and customer-application telemetry are outside this increment. Platform backup and recovery are documented separately in the [platform recovery guide](../../../rivergate/docs/operations/platform-recovery.md).
