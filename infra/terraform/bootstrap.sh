#!/usr/bin/env bash
# First boot: turns a blank Ubuntu server into the cluster. Safe to run again.
set -euxo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml HOME=/root

# Oracle's Ubuntu image rejects all but SSH in iptables. The cloud security list
# already filters traffic, and these two rules would break pod networking.
iptables -D INPUT -j REJECT --reject-with icmp-host-prohibited || true
iptables -D FORWARD -j REJECT --reject-with icmp-host-prohibited || true
netfilter-persistent save || true

# Room to absorb short memory spikes on a 6 GB server.
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

mkdir -p /etc/rancher/k3s /var/lib/rancher/k3s/server/manifests
cat > /etc/rancher/k3s/config.yaml <<'CFG'
write-kubeconfig-mode: "0600"
secrets-encryption: true
disable-cloud-controller: true
kubelet-arg: ["fail-swap-on=false", "system-reserved=memory=300Mi"]
CFG
cat > /var/lib/rancher/k3s/server/manifests/traefik-config.yaml <<'CFG'
apiVersion: helm.cattle.io/v1
kind: HelmChartConfig
metadata: { name: traefik, namespace: kube-system }
spec:
  valuesContent: |-
    service: { spec: { externalTrafficPolicy: Local } }
    persistence: { enabled: true, size: 128Mi }
    ports: { web: { http: { redirections: { entryPoint: { to: websecure, scheme: https, permanent: true } } } } }
    certificatesResolvers: { letsencrypt: { acme: { storage: /data/acme.json, httpChallenge: { entryPoint: web } } } }
CFG

if ! command -v k3s; then
  curl -fsSL --retry 5 -o /tmp/k3s 'https://github.com/k3s-io/k3s/releases/download/v1.37.4%2Bk3s1/k3s-arm64'
  echo '01b36617b995c4f796072a711c52eb82631cb7340e0de07884b80ff6125118f0  /tmp/k3s' | sha256sum -c -
  install -m 0755 /tmp/k3s /usr/local/bin/k3s
  ln -sf k3s /usr/local/bin/kubectl
  cat > /etc/systemd/system/k3s.service <<'UNIT'
[Unit]
Description=k3s
Wants=network-online.target
After=network-online.target
[Service]
Type=notify
ExecStartPre=-/sbin/modprobe br_netfilter
ExecStartPre=-/sbin/modprobe overlay
ExecStart=/usr/local/bin/k3s server
KillMode=process
Delegate=yes
LimitNOFILE=1048576
TasksMax=infinity
TimeoutStartSec=0
Restart=always
RestartSec=5s
[Install]
WantedBy=multi-user.target
UNIT
  systemctl daemon-reload
fi
systemctl enable --now k3s
until kubectl get nodes | grep ' Ready' >/dev/null; do sleep 5; done

[ -x /opt/oci/bin/oci ] || { python3 -m venv /opt/oci && /opt/oci/bin/pip install -q oci-cli==3.99.1; }

# Vault -> Kubernetes, using the server's own identity. No password is stored here.
cat > /opt/skeleton/sync-secrets.sh <<'SYNC'
#!/usr/bin/env bash
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
sync() { # vault-secret namespace k8s-secret
  local value
  value="$(/opt/oci/bin/oci secrets secret-bundle get-secret-bundle-by-name --auth instance_principal \
    --vault-id '${vault_id}' --secret-name "$1" --query 'data."secret-bundle-content".content' --raw-output)"
  printf 'apiVersion: v1\nkind: Secret\nmetadata: { name: %s, namespace: %s }\ndata: { password: %s }\n' "$3" "$2" "$value" |
    /usr/local/bin/kubectl apply -f -
}
sync db-staging staging db-credentials
sync db-prod prod db-credentials
sync grafana-admin observability grafana-admin
SYNC

cat > /opt/skeleton/backup.sh <<'BACKUP'
#!/usr/bin/env bash
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
file="$(mktemp)"; trap 'rm -f "$file"' EXIT
/usr/local/bin/kubectl exec -n prod db-0 -- pg_dump -U skeleton -Fc skeleton > "$file"
test -s "$file"
/opt/oci/bin/oci os object put --auth instance_principal --bucket-name '${backup_bucket}' \
  --file "$file" --name "prod/$(date -u +%Y-%m-%dT%H%M%SZ).dump" --no-multipart
BACKUP
chmod 0700 /opt/skeleton/*.sh

cat > /etc/systemd/system/skeleton-backup.service <<'UNIT'
[Service]
Type=oneshot
ExecStart=/opt/skeleton/backup.sh
UNIT
cat > /etc/systemd/system/skeleton-backup.timer <<'UNIT'
[Timer]
OnCalendar=*-*-* 21:00:00 UTC
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl daemon-reload
systemctl enable --now skeleton-backup.timer

raw=https://raw.githubusercontent.com/cloudyurl/walking-skeleton/main
curl -fsSL --retry 5 "$raw/scripts/install-cluster.sh" -o /opt/skeleton/install-cluster.sh
bash /opt/skeleton/install-cluster.sh
# New IAM rules can take a few minutes to apply.
for _ in $(seq 1 40); do /opt/skeleton/sync-secrets.sh && break; sleep 15; done
kubectl get secret -n prod db-credentials
curl -fsSL --retry 5 "$raw/deploy/argocd/applications.yaml" | kubectl apply -f -
touch /opt/skeleton/ready
