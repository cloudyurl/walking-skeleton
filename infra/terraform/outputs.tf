output "public_ip" {
  value = oci_core_public_ip.node.ip_address
}

output "staging_url" {
  value = "https://staging.${oci_core_public_ip.node.ip_address}.sslip.io"
}

output "prod_url" {
  value = "https://app.${oci_core_public_ip.node.ip_address}.sslip.io"
}

output "bastion_id" {
  value = oci_bastion_bastion.main.id
}

output "instance_id" {
  value = oci_core_instance.node.id
}

output "private_ip" {
  value = oci_core_instance.node.private_ip
}
