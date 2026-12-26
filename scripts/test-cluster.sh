#!/usr/bin/env bash
# Deploys everything to the current (throwaway) cluster and proves that it works:
# signature policy, ingress, logs, traces and metrics. IMAGE_SHA picks a signed release.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${IMAGE_SHA:?}" "${REGISTRY:?}"
host="${HOST:-staging.localtest.me}"
url="https://$host:${HTTPS_PORT:-443}"
work="$(mktemp -d)"
trap 'kill $(jobs -p) 2>/dev/null || true' EXIT
retry() { local _; for _ in $(seq 1 "$1"); do "${@:2}" && return 0; sleep 5; done; echo "FAILED: ${*:2}" >&2; return 1; }
digest() { docker buildx imagetools inspect "$REGISTRY/$1:sha-$IMAGE_SHA" --format '{{.Manifest.Digest}}'; }

for ns in staging prod; do
  kubectl create secret generic db-credentials -n "$ns" --from-literal=password="$(openssl rand -hex 16)"
done
kubectl create secret generic grafana-admin -n observability --from-literal=password="$(openssl rand -hex 16)"
kubectl apply -k deploy/platform
kubectl apply -k deploy/policies
kubectl wait --for=jsonpath='{.status.conditionStatus.ready}'=true --timeout=120s ivpol/signed-by-release-workflow vpol/allowed-images

web="$REGISTRY/web@$(digest web)"
kubectl kustomize deploy/envs/staging | sed -e "s|registry.invalid/api:unset|$REGISTRY/api@$(digest api)|" \
  -e "s|registry.invalid/web:unset|$web|" -e "s|host.invalid|$host|" > "$work/staging.yaml"

pod() { # image -> server-side dry run, which goes through the admission policies
  kubectl apply --dry-run=server -f - <<YAML 2>&1
apiVersion: v1
kind: Pod
metadata: { name: probe, namespace: staging }
spec:
  securityContext: { runAsNonRoot: true, runAsUser: 101, seccompProfile: { type: RuntimeDefault } }
  containers: [{ name: probe, image: "$1", securityContext: { allowPrivilegeEscalation: false, capabilities: { drop: [ALL] } } }]
YAML
}
expect_denied() { # reason-pattern image
  local out; if out="$(pod "$2")"; then echo "NOT DENIED: $2" >&2; return 1; fi
  grep -q "$1" <<<"$out" || { echo "$out" >&2; return 1; }
}
accepted() { pod "$1" >/dev/null; }

echo "== Policy: images from elsewhere are refused"
expect_denied 'Only walking-skeleton images' docker.io/library/nginx:latest
echo "== Policy: the signed release is accepted"
retry 6 accepted "$web"
echo "== Policy: an image signed by any other workflow is refused"
sed -E 's#workflows/(release|build-and-publish).yml#workflows/other.yml#' deploy/policies/images.yaml | kubectl apply -f - >/dev/null
retry 12 expect_denied 'not signed by the build workflow' "$web"
kubectl apply -k deploy/policies >/dev/null
retry 12 accepted "$web"

echo "== Deploy"
kubectl apply -f "$work/staging.yaml" >/dev/null
for d in alloy loki tempo prometheus grafana; do kubectl rollout status -n observability "deploy/$d" --timeout=300s; done
kubectl rollout status -n staging statefulset/db --timeout=180s
for d in api web; do kubectl rollout status -n staging "deploy/$d" --timeout=300s; done

echo "== Ingress"
version() { curl -fsSk -m 5 "$url/api/version" | grep "$IMAGE_SHA"; }
retry 24 version

echo "== Follow one request through logs, traces and metrics"
correlation="cluster-$(openssl rand -hex 8)"; trace="$(openssl rand -hex 16)"
curl -fsSk -o /dev/null -H "X-Correlation-ID: $correlation" -H "traceparent: 00-$trace-$(openssl rand -hex 8)-01" "$url/api/greetings"
kubectl port-forward -n observability svc/loki 13100:3100 >/dev/null &
kubectl port-forward -n observability svc/tempo 13200:3200 >/dev/null &
kubectl port-forward -n observability svc/prometheus 19090:9090 >/dev/null &
sleep 3
logs() { curl -fsSG localhost:13100/loki/api/v1/query_range --data-urlencode "query={environment=\"staging\",service=\"$1\"} |= \"$correlation\"" | grep "$trace" >/dev/null; }
spans() { curl -fsS -H 'Accept: application/json' "localhost:13200/api/traces/$trace" | grep 'FROM greeting' >/dev/null; }
metrics() { curl -fsSG localhost:19090/api/v1/query --data-urlencode 'query=up{job="api",environment="staging"}' | grep '"1"' >/dev/null; }
retry 24 logs web && retry 24 logs api && echo "logs ok"
retry 24 spans && echo "trace reaches the SQL query"
retry 24 metrics && echo "metrics ok"

echo "== Argo CD accepts the project and syncs main"
kubectl apply -f deploy/argocd/applications.yaml
synced() { [ "$(kubectl get application "$1" -n argocd -o jsonpath='{.status.sync.status}')" = Synced ]; }
retry 24 synced policies
retry 24 synced platform

kubectl get pods -A
kubectl top node || true
kubectl top pods -A --sort-by=memory || true
