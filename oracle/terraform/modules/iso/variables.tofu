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
