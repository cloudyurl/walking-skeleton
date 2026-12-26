data "oci_identity_availability_domains" "all" {
  compartment_id = var.tenancy_ocid
}

data "oci_core_images" "ubuntu" {
  compartment_id           = var.tenancy_ocid
  operating_system         = "Canonical Ubuntu"
  operating_system_version = "24.04"
  shape                    = "VM.Standard.A1.Flex"
  sort_by                  = "TIMECREATED"
  sort_order               = "DESC"
}

resource "oci_core_instance" "node" {
  compartment_id      = oci_identity_compartment.app.id
  availability_domain = data.oci_identity_availability_domains.all.availability_domains[var.availability_domain_index].name
  display_name        = "skeleton-node"
  shape               = "VM.Standard.A1.Flex"

  shape_config {
    ocpus         = var.ocpus
    memory_in_gbs = var.memory_gb
  }

  source_details {
    source_type             = "image"
    source_id               = data.oci_core_images.ubuntu.images[0].id
    boot_volume_size_in_gbs = var.boot_volume_gb
  }

  create_vnic_details {
    subnet_id        = oci_core_subnet.public.id
    assign_public_ip = false
    hostname_label   = "node"
  }

  # Only the newer metadata service, which blocks simple request-forgery attacks.
  instance_options {
    are_legacy_imds_endpoints_disabled = true
  }

  is_pv_encryption_in_transit_enabled = true

  metadata = {
    ssh_authorized_keys = var.ssh_public_key
    user_data = base64gzip(templatefile("${path.module}/cloud-init.yaml", {
      bootstrap = base64encode(templatefile("${path.module}/bootstrap.sh", {
        compartment_id = oci_identity_compartment.app.id
        vault_id       = oci_kms_vault.main.id
        backup_bucket  = oci_objectstorage_bucket.backups.name
      }))
    }))
  }

  lifecycle {
    # A newer Ubuntu image must not replace the server and its data.
    ignore_changes = [source_details[0].source_id, metadata]
  }
}

data "oci_core_private_ips" "node" {
  ip_address = oci_core_instance.node.private_ip
  subnet_id  = oci_core_subnet.public.id
}

# Reserved, so the address and hostnames survive a rebuild.
resource "oci_core_public_ip" "node" {
  compartment_id = oci_identity_compartment.app.id
  lifetime       = "RESERVED"
  display_name   = "skeleton"
  private_ip_id  = data.oci_core_private_ips.node.private_ips[0].id
}
