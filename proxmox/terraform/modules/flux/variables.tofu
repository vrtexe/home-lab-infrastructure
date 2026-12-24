variable "flux_config" {
  type = object({
    name       = optional(string, "flux2")
    chart      = optional(string, "flux2")
    version    = optional(string, "2.19.0")
    repository = optional(string, "https://fluxcd-community.github.io/helm-charts")
    namespace  = optional(string, "flux-system")
    values     = optional(map(any), {})
  })

  default = {}
}

variable "flux_sync_config" {
  type = object({
    name       = optional(string, "flux2-sync")
    chart      = optional(string, "flux2-sync")
    version    = optional(string, "1.15.0")
    repository = optional(string, "https://fluxcd-community.github.io/helm-charts")
    git_url    = optional(string, "https://github.com/vrtexe/homelab-flux.git")
    git_branch = optional(string, "main")
    path       = optional(string, ".")
    interval   = optional(string, "5m")
    values     = optional(map(any), {})
  })

  default = {}
}

variable "flux_git_token" {
  description = "GitHub personal access token for Flux git repository access"
  type        = string
  sensitive   = true
  default     = ""
}
