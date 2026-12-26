#!/usr/bin/env bash
# Runs Terraform against Oracle with your signed-in CLI session.
# Usage: scripts/infra.sh plan | apply | output
set -euo pipefail
cd "$(dirname "$0")/../infra/terraform"
export OCI_CLI_PROFILE="${OCI_PROFILE:-SHOP}" OCI_CLI_AUTH=security_token SUPPRESS_LABEL_WARNING=True
region="${OCI_REGION:-ap-hyderabad-1}"
tenancy="$(awk -F= -v p="[$OCI_CLI_PROFILE]" '/^\[/{on=($0==p)} on&&/^tenancy/{gsub(/ /,"",$2);print $2}' ~/.oci/config)"
namespace="$(oci os ns get --query data --raw-output)"
bucket=skeleton-tfstate
oci os bucket get --name "$bucket" >/dev/null 2>&1 ||
  oci os bucket create --name "$bucket" --compartment-id "$tenancy" --versioning Enabled --public-access-type NoPublicAccess >/dev/null
export TF_VAR_tenancy_ocid="$tenancy" TF_VAR_region="$region" TF_VAR_oci_profile="$OCI_CLI_PROFILE"
key="${SSH_KEY:-$HOME/.ssh/walking-skeleton}"
[ -f "$key" ] || ssh-keygen -q -t ed25519 -N "" -C walking-skeleton -f "$key"
TF_VAR_ssh_public_key="$(cat "$key.pub")"; export TF_VAR_ssh_public_key
terraform init -input=false -reconfigure -backend-config="bucket=$bucket" -backend-config="namespace=$namespace" \
  -backend-config="region=$region" -backend-config="auth=SecurityToken" -backend-config="config_file_profile=$OCI_CLI_PROFILE" >/dev/null
terraform "$@"
