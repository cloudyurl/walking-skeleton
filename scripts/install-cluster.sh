#!/usr/bin/env bash
# Installs Argo CD and Kyverno, pinned and checksum-verified, then hands over to Git.
# Used on the Oracle server and for local cluster tests. Needs kubectl access.
set -euo pipefail
work="$(mktemp -d)"
fetch() { # url sha256 file
  curl -fsSL --retry 5 "$1" -o "$work/$3"
  echo "$2  $work/$3" | sha256sum -c - >/dev/null
}
fetch https://raw.githubusercontent.com/argoproj/argo-cd/v3.6.7/manifests/core-install.yaml \
  4ef58c3726ada9932de025ac6891cf473e2aefacfbf4d70b63a44f287947094f argocd.yaml
fetch https://github.com/kyverno/kyverno/releases/download/v1.20.0/install.yaml \
  a93cbe980ce77142f6a5b2c0fdee72a2aaa7b1d0434116d2adbed1909dc9483e kyverno.yaml

for ns in argocd observability staging prod; do
  kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -
done
for ns in staging prod observability; do
  kubectl label namespace "$ns" --overwrite pod-security.kubernetes.io/enforce=restricted
done

kubectl apply --server-side --force-conflicts -f "$work/kyverno.yaml"
kubectl apply --server-side --force-conflicts -n argocd -f "$work/argocd.yaml"
# Not used here, and memory is scarce.
kubectl scale -n kyverno --replicas=0 deploy/kyverno-background-controller deploy/kyverno-cleanup-controller deploy/kyverno-reports-controller
kubectl scale -n argocd --replicas=0 deploy/argocd-applicationset-controller
kubectl rollout status -n kyverno deploy/kyverno-admission-controller --timeout=600s
kubectl rollout status -n argocd deploy/argocd-repo-server --timeout=600s
