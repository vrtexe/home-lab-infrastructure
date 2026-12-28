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
    # KubePrism (Talos' local API load balancer), so Cilium doesn't depend on a node IP
    kubernetes = optional(object({
      control_plane_ip   = optional(string, "localhost")
      control_plane_port = optional(string, "7445")
      }), {
      control_plane_ip   = "localhost"
      control_plane_port = "7445"
    })
  })

  default = {}
}
