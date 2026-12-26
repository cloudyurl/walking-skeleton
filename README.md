# Walking Skeleton

React, Spring Boot and PostgreSQL, with the delivery pipeline, security checks and
observability of a production system already in place.

## Start

Needs Docker with about 4 GB of memory.

```bash
make up
```

- App: http://localhost:8088
- Grafana: http://localhost:3000/d/skeleton

`make test` runs unit and integration tests. `make test-api` and `make test-ui` run the
automation suites. Point them at any environment with `BASE_URL=https://...`.

## Layout

| Path | What it is |
|---|---|
| `apps/api` | Spring Boot API, Flyway migrations, tests against a real PostgreSQL |
| `apps/web` | React app, served by nginx, which also proxies `/api` |
| `automation/api`, `automation/ui`, `automation/load` | API, browser and load tests for any environment |
| `deploy/base`, `deploy/envs` | Kubernetes manifests for the app |
| `deploy/platform` | Loki, Tempo, Prometheus, Grafana and Alloy; the config is shared with `compose.yaml` |
| `deploy/policies` | Rules that reject unsigned images |
| `infra/terraform` | Oracle Cloud network, server, secrets and backups |

## Follow one request

The browser creates an `X-Correlation-ID` and a W3C `traceparent` for each call. The page
shows both IDs, and every error response includes the correlation ID.

1. Paste either ID into the box at the top of the Grafana dashboard to see its logs.
2. Open a log line and choose **Trace** to see the request down to the SQL query.

## How a change reaches production

1. A pull request must pass `ci-ok` and the security checks.
2. Merging builds each image once, scans it, attaches an SBOM and provenance, and signs it.
3. The exact image digests are committed to `env/staging`. Argo CD deploys them and both suites run.
4. After approval, the same digests are committed to `env/prod`.

`git log origin/env/prod` lists every production release with its commit, pull request,
approver and workflow run. See [docs/runbook.md](docs/runbook.md) for incidents and rollback.
