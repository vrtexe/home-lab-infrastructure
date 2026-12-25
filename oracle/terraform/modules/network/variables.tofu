variable "compartment_id" {
  description = "OCID of the compartment to create the network in"
  type        = string
}

variable "name" {
  description = "Prefix for the network resource names"
  type        = string
}

variable "dns_label" {
  description = "DNS label of the VCN (alphanumeric, max 15 chars)"
  type        = string
  default     = "talos"
}

variable "vcn_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "admin_cidrs" {
  description = "Extra CIDRs allowed to reach the Talos (50000) and Kubernetes (6443) APIs"
  type        = list(string)
}
