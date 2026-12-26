variable "oci_user_ocid" {
  description = "OCID of the user owning the API key"
  type        = string
  sensitive   = true
  default     = null
}

variable "oci_fingerprint" {
  description = "Fingerprint of the API key"
  type        = string
  sensitive   = true
  default     = null
}

variable "oci_private_key" {
  description = "API private key: PEM, base64-encoded PEM, or the base64 body between the BEGIN/END lines"
  type        = string
  sensitive   = true
  default     = null
}

variable "oci_private_key_path" {
  description = "Path to the API private key (.pem), kept outside the repo"
  type        = string
  default     = null
}

variable "oci_config_profile" {
  description = "Profile in ~/.oci/config to fall back to when the key variables are not set"
  type        = string
  default     = null
}

variable "oci_region" {
  description = "OCI region (your home region for Always Free A1 capacity), e.g. eu-frankfurt-1"
  type        = string
}

variable "tenancy_ocid" {
  description = "Tenancy OCID (root compartment)"
  type        = string
}

variable "compartment_ocid" {
  description = "Compartment to create everything in; defaults to the tenancy root"
  type        = string
  default     = null
}

variable "availability_domain_index" {
  description = "Which availability domain to use (try another one on 'Out of host capacity')"
  type        = number
  default     = 0
}

variable "admin_cidrs" {
  description = "Extra CIDRs allowed to reach the Talos and Kubernetes APIs. Normally [], because the home-address job keeps the home address allowed; set your own IP (x.x.x.x/32) while building the cluster or when that job is down"
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.admin_cidrs : can(cidrhost(c, 0)) && !endswith(c, "/0")])
    error_message = "admin_cidrs must be valid CIDRs and must not be open to the whole internet (/0)."
  }
}

variable "home_address_public_key" {
  description = "Public half (PEM) of the API key of the home-address job; the private half is only in OpenBao"
  type        = string
}

variable "console_ssh_public_key_path" {
  description = "SSH public key used for OCI console connections (serial/VNC); null to skip"
  type        = string
  default     = null
}

variable "vcn_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "talos_image" {
  description = "Talos image configuration"
  type = object({
    version      = optional(string, "v1.14.9")
    platform     = optional(string, "oracle")
    architecture = optional(string, "arm64")
    config       = optional(map(any), {})
  })
  default = {}
}

variable "import_image" {
  description = "Import the Talos custom image; only needed to create a node (uses the custom-image-count quota)"
  type        = bool
  default     = false
}

variable "kubernetes_version" {
  type    = string
  default = "1.36.1"
}

variable "cluster_name" {
  type    = string
  default = "talos-oci"
}

variable "kubeconfig_path" {
  description = "Path to the kubeconfig file"
  type        = string
  default     = ".data/kubeconfig.yaml"
}

variable "talos_config_path" {
  description = "Path to the Talos config file"
  type        = string
  default     = ".data/talos_config.yaml"
}

variable "cluster_data" {
  description = "Talos node layout; memory and disk are in GB"
  type = object({
    shape        = optional(string, "VM.Standard.A1.Flex")
    ocpus        = number
    memory       = number
    disk         = number
    install_disk = optional(string, "/dev/sda")
    control_planes = map(object({
      name       = string
      name_vm    = string
      private_ip = string
      ocpus      = optional(number)
      memory     = optional(number)
      disk       = optional(number)
    }))
    workers = map(object({
      name       = string
      name_vm    = string
      private_ip = string
      ocpus      = optional(number)
      memory     = optional(number)
      disk       = optional(number)
    }))
  })

  validation {
    condition     = length(var.cluster_data.control_planes) > 0
    error_message = "At least one control plane is required."
  }
}
