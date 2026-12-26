resource "oci_kms_vault" "main" {
  compartment_id = oci_identity_compartment.app.id
  display_name   = "skeleton"
  vault_type     = "DEFAULT"
}

resource "oci_kms_key" "main" {
  compartment_id      = oci_identity_compartment.app.id
  display_name        = "skeleton"
  management_endpoint = oci_kms_vault.main.management_endpoint
  protection_mode     = "SOFTWARE"
  key_shape {
    algorithm = "AES"
    length    = 32
  }
}

# Oracle generates the values, so they never appear in Terraform state or Git.
resource "oci_vault_secret" "passwords" {
  for_each               = toset(["db-staging", "db-prod", "grafana-admin"])
  compartment_id         = oci_identity_compartment.app.id
  vault_id               = oci_kms_vault.main.id
  key_id                 = oci_kms_key.main.id
  secret_name            = each.key
  enable_auto_generation = true
  secret_generation_context {
    generation_type     = "PASSPHRASE"
    generation_template = "DBAAS_DEFAULT_PASSWORD"
    passphrase_length   = 30
  }
}

data "oci_objectstorage_namespace" "main" {
  compartment_id = var.tenancy_ocid
}

resource "oci_objectstorage_bucket" "backups" {
  compartment_id = oci_identity_compartment.app.id
  namespace      = data.oci_objectstorage_namespace.main.namespace
  name           = "skeleton-backups"
  access_type    = "NoPublicAccess"
  versioning     = "Enabled"
}

# The server signs in as itself: it can read its own secrets and add backups.
resource "oci_identity_dynamic_group" "node" {
  compartment_id = var.tenancy_ocid
  name           = "skeleton-node"
  description    = "The walking skeleton server"
  matching_rule  = "instance.compartment.id = '${oci_identity_compartment.app.id}'"
}

resource "oci_identity_policy" "node" {
  compartment_id = oci_identity_compartment.app.id
  name           = "skeleton-node"
  description    = "Least privilege for the walking skeleton server"
  statements = [
    "Allow dynamic-group ${oci_identity_dynamic_group.node.name} to read secret-bundles in compartment id ${oci_identity_compartment.app.id}",
    "Allow dynamic-group ${oci_identity_dynamic_group.node.name} to read buckets in compartment id ${oci_identity_compartment.app.id}",
    "Allow dynamic-group ${oci_identity_dynamic_group.node.name} to manage objects in compartment id ${oci_identity_compartment.app.id} where all {target.bucket.name='${oci_objectstorage_bucket.backups.name}', request.permission='OBJECT_CREATE'}",
  ]
}
