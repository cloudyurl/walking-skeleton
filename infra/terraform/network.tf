resource "oci_identity_compartment" "app" {
  compartment_id = var.tenancy_ocid
  name           = "walking-skeleton"
  description    = "Everything that belongs to the walking skeleton"
  enable_delete  = false
}

resource "oci_core_vcn" "main" {
  compartment_id = oci_identity_compartment.app.id
  display_name   = "skeleton"
  cidr_blocks    = ["10.20.0.0/16"]
  dns_label      = "skeleton"
}

resource "oci_core_internet_gateway" "main" {
  compartment_id = oci_identity_compartment.app.id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "internet"
}

resource "oci_core_route_table" "public" {
  compartment_id = oci_identity_compartment.app.id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "public"
  route_rules {
    destination       = "0.0.0.0/0"
    network_entity_id = oci_core_internet_gateway.main.id
  }
}

# Replaces Oracle's default list, which opens SSH to the whole internet.
resource "oci_core_security_list" "public" {
  compartment_id = oci_identity_compartment.app.id
  vcn_id         = oci_core_vcn.main.id
  display_name   = "public"

  egress_security_rules {
    destination = "0.0.0.0/0"
    protocol    = "all"
  }

  dynamic "ingress_security_rules" {
    for_each = toset([80, 443])
    content {
      source   = "0.0.0.0/0"
      protocol = "6"
      tcp_options {
        min = ingress_security_rules.value
        max = ingress_security_rules.value
      }
    }
  }

  # SSH only from inside the subnet, which is where the Bastion service connects from.
  ingress_security_rules {
    source   = "10.20.1.0/24"
    protocol = "6"
    tcp_options {
      min = 22
      max = 22
    }
  }
}

resource "oci_core_subnet" "public" {
  compartment_id    = oci_identity_compartment.app.id
  vcn_id            = oci_core_vcn.main.id
  display_name      = "public"
  cidr_block        = "10.20.1.0/24"
  dns_label         = "public"
  route_table_id    = oci_core_route_table.public.id
  security_list_ids = [oci_core_security_list.public.id]
}

resource "oci_bastion_bastion" "main" {
  compartment_id               = oci_identity_compartment.app.id
  bastion_type                 = "STANDARD"
  name                         = "skeleton"
  target_subnet_id             = oci_core_subnet.public.id
  client_cidr_block_allow_list = ["0.0.0.0/0"]
  max_session_ttl_in_seconds   = 10800
}
