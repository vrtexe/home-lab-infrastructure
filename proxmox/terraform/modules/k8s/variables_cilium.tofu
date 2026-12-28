variable "cilium_config" {
  type = object({
    name       = optional(string, "cilium")
    chart      = optional(string, "cilium")
    version    = optional(string, "1.19.12")
    repository = optional(string, "oci://quay.io/cilium/charts")
    operator = optional(object({
      replicas = optional(number, 1)
      }), {
      replicas = 1
    })
    kubernetes = optional(object({
      control_plane_ip   = optional(string, "192.168.100.20")
      control_plane_port = optional(string, "6443")
      }), {
      control_plane_ip   = "192.168.100.20"
      control_plane_port = "6443"
    })
  })

  default = {}
}
