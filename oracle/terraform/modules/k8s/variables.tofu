variable "kubernetes_version" {
  type    = string
  default = "1.36.1"
}

variable "cluster_name" {
  type    = string
  default = "talos-cluster"
}

variable "cluster_endpoint" {
  description = "In-cluster Kubernetes API endpoint (control plane private IP)"
  type        = string
}

variable "health_check" {
  description = "Enable or disable health check"
  type        = bool
  default     = true
}

variable "cluster_image_url" {
  description = "URL to the Talos cluster installer image"
  type        = string
}

variable "install_disk" {
  type    = string
  default = "/dev/sda"
}

variable "control_planes" {
  description = "Control plane nodes as created by the vm module"
  type = map(object({
    name       = string
    private_ip = string
    public_ip  = string
  }))
}

variable "workers" {
  description = "Worker nodes as created by the vm module"
  type = map(object({
    name       = string
    private_ip = string
    public_ip  = string
  }))
}
