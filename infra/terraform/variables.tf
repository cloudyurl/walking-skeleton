variable "tenancy_ocid" {
  type = string
}

variable "region" {
  type    = string
  default = "ap-hyderabad-1"
}

variable "oci_profile" {
  type    = string
  default = "SHOP"
}

variable "availability_domain_index" {
  type        = number
  default     = 0
  description = "Change this if Oracle reports that the domain is out of Arm capacity."
}

variable "ocpus" {
  type    = number
  default = 1
  validation {
    condition     = var.ocpus <= 1
    error_message = "Only 1 OCPU of the Always Free Arm allowance is left."
  }
}

variable "memory_gb" {
  type    = number
  default = 6
  validation {
    condition     = var.memory_gb <= 6
    error_message = "Only 6 GB of the Always Free Arm allowance is left."
  }
}

variable "boot_volume_gb" {
  type    = number
  default = 50
}

variable "ssh_public_key" {
  type        = string
  description = "Used only through OCI Bastion; port 22 is closed to the internet."
}
