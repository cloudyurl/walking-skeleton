#!/usr/bin/env bash
# Private access to the server through OCI Bastion. Nothing is opened to the internet.
# Usage: scripts/access.sh grafana   Grafana on http://localhost:3001
#        scripts/access.sh ssh       shell on the server
set -euo pipefail
cd "$(dirname "$0")/.."
export OCI_CLI_PROFILE="${OCI_PROFILE:-SHOP}" OCI_CLI_AUTH=security_token SUPPRESS_LABEL_WARNING=True
region="${OCI_REGION:-ap-hyderabad-1}"
out() { terraform -chdir=infra/terraform output -raw "$1"; }
key="${SSH_KEY:-$HOME/.ssh/walking-skeleton}"

session="$(oci bastion session create-port-forwarding --bastion-id "$(out bastion_id)" \
  --target-private-ip "$(out private_ip)" --target-port 22 --ssh-public-key-file "$key.pub" \
  --session-ttl 10800 --wait-for-state SUCCEEDED --query 'data.resources[0].identifier' --raw-output)"
ssh -i "$key" -o StrictHostKeyChecking=accept-new -o ExitOnForwardFailure=yes -fN \
  -L 2222:"$(out private_ip)":22 -p 22 "$session@host.bastion.$region.oci.oraclecloud.com"
trap 'pkill -f "^ssh .*2222:.*$session"' EXIT
node=(ssh -i "$key" -o StrictHostKeyChecking=accept-new -o HostKeyAlias=skeleton-node -p 2222 ubuntu@localhost)

case "${1:-ssh}" in
  ssh) "${node[@]}" ;;
  grafana)
    echo "Grafana: http://localhost:3001  user: admin  password:"
    "${node[@]}" "sudo k3s kubectl get secret -n observability grafana-admin -o jsonpath='{.data.password}' | base64 -d; echo"
    "${node[@]}" -L 3001:localhost:3001 "sudo k3s kubectl port-forward -n observability svc/grafana 3001:3000" ;;
  *) echo "Unknown target: $1" >&2; exit 1 ;;
esac
