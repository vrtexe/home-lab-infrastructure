variable "compartment_id" {
  description = "OCID of the compartment to create the instances and image in"
  type        = string
}

variable "subnet_id" {
  description = "OCID of the subnet to attach the nodes to"
  type        = string
}

variable "nsg_ids" {
  description = "OCIDs of the network security groups the nodes belong to"
  type        = list(string)
}

variable "availability_domain_index" {
  description = "Index into the region's availability domains (A1 capacity differs per AD)"
  type        = number
  default     = 0
}

variable "cluster_name" {
  type = string
}

variable "talos_image" {
  description = "Talos Image Factory data (talos_image_factory_urls)"
  type = object({
    talos_version = string
    schematic_id  = string
    platform      = string
    architecture  = string
    urls = object({
      disk_image = string
    })
  })
}

variable "console_public_key" {
  description = "SSH public key for serial/VNC console connections; null disables them"
  type        = string
  default     = null
}

variable "import_image" {
  description = "Import the Talos custom image; only needed to create a node (uses the custom-image-count quota)"
  type        = bool
  default     = false
}

variable "image_shapes" {
  description = "Shapes the imported custom image is marked compatible with"
  type        = list(string)
  default     = ["VM.Standard.A1.Flex"]
}

variable "cluster_data" {
  description = "Cluster data for the Talos nodes"
  type = object({
    shape        = string
    ocpus        = number
    memory       = number
    disk         = number
    install_disk = string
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
}
