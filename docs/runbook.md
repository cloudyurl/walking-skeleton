# Runbook

## Roll back

Run the **Rollback** workflow and choose the environment. By default it returns to the
previous release. It does not undo database migrations, so each migration must also work
with the version before it.

## Investigate a report

Ask for the correlation ID shown on the page and paste it into the Grafana dashboard.

## API down
Check the pod's events and last logs. If readiness fails but liveness passes, the database is the likely cause.

## High error rate
Compare the start time with `git log origin/env/prod`. If it matches a release, roll back first and investigate after.

## Slow requests
Open a slow trace in Tempo and compare the SQL spans with the total.

## Database
Pending connections mean slow queries or a pool that is too small (`DB_POOL_SIZE`).
Backups run nightly to the `skeleton-backups` bucket. Restore one with
`pg_restore --clean --if-exists -U skeleton -d skeleton`.

## Disk filling up
Loki stops accepting logs at 90% ("Ingester is shutting down"). Remove unused images with
`k3s crictl rmi --prune`, or shorten the retention in `deploy/platform/loki.yaml`.

## Service objectives

| Objective | Target | Measured by |
|---|---|---|
| Successful API requests | 99% over 30 days | `HighErrorRate` alert |
| p95 latency | under 500 ms | `SlowRequests` alert |
