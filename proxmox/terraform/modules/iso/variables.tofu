variable "talos_image" {
  description = "Talos image configuration"
  type = object({
    version      = optional(string, "v1.13.14")
    platform     = optional(string, "nocloud")
    architecture = optional(string, "amd64")
    config       = optional(map(any), {})
  })
  default = {}
}
