terraform {
  required_version = ">= 1.12"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = "~> 10.0"
    }
  }
  # Bucket, namespace and region come from scripts/infra.sh.
  backend "oci" {
    key = "walking-skeleton/terraform.tfstate"
  }
}

provider "oci" {
  region              = var.region
  auth                = "SecurityToken"
  config_file_profile = var.oci_profile
}
