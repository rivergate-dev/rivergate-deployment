# Rivergate deployment and local development

This repository contains the local Docker Compose stack, credential initialization script, Prometheus scrape and alert examples, and deployment operations guides. Compose uses the sibling [`rivergate` application repo](../rivergate) for the API, worker, and dashboard source. The development dashboard is the authenticated product dashboard, not the public rivergate.dev website.

## Local stack

Run from this repository or use `make -C rivergate-deployment` from the workspace parent:

```sh
make up
```

`make up` initializes local credentials on a fresh workspace and starts PostgreSQL, Redis, the API, worker, and dashboard. Run `make dev-init` directly only when initializing a fresh deployment checkout. It refuses to overwrite existing credentials. Open the dashboard at `http://127.0.0.1:5173` and the API health endpoint at `http://127.0.0.1:8080/health/live`.

The local stack provisions an owner-only platform backup key and persistent private backup directory. Use `make bootstrap-admin` to create the one-time local administrator. Stop the stack with `make down`. See [local development](docs/operations/development.md) for setup, configuration, and integration-test instructions, [OSIRIS verification](docs/operations/phase-8-observability.md) for telemetry checks, and the core [platform recovery guide](../rivergate/docs/operations/platform-recovery.md) for restore procedures.

See [deployment architecture](docs/architecture.md) for deployment boundaries and remaining production work.

## Deployment files

- `compose.yaml`: loopback-bound local development services and their health checks.
- `deployments/observability/`: Prometheus scrape and alert-rule examples. Rivergate does not bundle Prometheus, Grafana, or notification delivery.
- `scripts/dev-init.sh`: explicit local-only credential generation. Secret values are not printed.

The application Helm chart and Operator chart are in [`rivergate-helm`](../rivergate-helm); the Kubernetes controller source is in [`rivergate-operator`](../rivergate-operator).
