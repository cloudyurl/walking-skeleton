# 2. Controlled promotion from DEV to QA to PROD

**Context.** Argo CD deploys whatever is on the `env/*` branches. The project needs a
pipeline where one release moves through each stage and cannot skip one.

**Decisions**
- A release is one commit SHA with fixed image and chart digests. It is built once.
- GitHub Actions deploys with Helm and replaces Argo CD.
- Kubernetes trusts GitHub's short-lived tokens, with one identity per environment. No kubeconfig is stored.
- Oracle's OIDC trust is used only to open the Bastion tunnel.
- Each stage signs evidence for the digests it tested. The next stage and the cluster both check it.
- QA replaces staging as a new namespace with its data copied, because namespaces cannot be renamed.

**Limits.** The owner of a personal GitHub account can change every rule here. Bypasses
can be made visible, not impossible. Separate approval needs a second person.

**Order.** Trust both workflow names, secure access, Helm chart, DEV, QA, PROD, remove
Argo CD, enforce evidence, audit and alerts, then extract the template.
