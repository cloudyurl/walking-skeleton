# 1. Architecture for one small server

**Context.** The free Oracle allowance left is 1 Arm core and 6 GB of memory.

**Decisions**
- k3s, with staging and prod as separate namespaces on one server.
- Argo CD pulls from Git. GitHub holds no credentials for the server.
- Manifests are rendered in CI with image digests and committed to `env/*` branches, so what was approved is exactly what runs.
- One replica of each service. Rolling updates still avoid downtime during a release.
- Grafana, the Kubernetes API and SSH are not public. They are reached through OCI Bastion.

**Consequences.** The server is a single point of failure, and staging shares its CPU with
prod. For real banking workloads, use separate accounts, several availability domains,
a managed database and a disaster recovery site.
