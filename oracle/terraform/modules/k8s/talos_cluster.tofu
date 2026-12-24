resource "talos_machine_secrets" "this" {}

locals {
  # OCI has no L2 VIP: the public IP is the endpoint, the private IP names the node.
  # Naming the node by its public IP makes apid forward to itself through the internet
  # gateway, which the security list only allows from admin_cidrs.
  bootstrap_node      = values(var.control_planes)[0]
  talos_endpoints     = [for k, v in var.control_planes : v.public_ip]
  public_api_endpoint = "https://${local.bootstrap_node.public_ip}:6443"
}

data "talos_client_configuration" "this" {
  cluster_name         = var.cluster_name
  client_configuration = talos_machine_secrets.this.client_configuration
  endpoints            = local.talos_endpoints
  nodes                = [local.bootstrap_node.private_ip]
}

resource "talos_machine_bootstrap" "this" {
  depends_on = [talos_machine_configuration_apply.control_plane]

  client_configuration = talos_machine_secrets.this.client_configuration
  node                 = local.bootstrap_node.private_ip
  endpoint             = local.bootstrap_node.public_ip
}

resource "talos_cluster_kubeconfig" "this" {
  depends_on           = [talos_machine_bootstrap.this]
  client_configuration = talos_machine_secrets.this.client_configuration
  node                 = local.bootstrap_node.private_ip
  endpoint             = local.bootstrap_node.public_ip
}

data "talos_cluster_health" "talos_health" {
  depends_on = [talos_machine_bootstrap.this, talos_machine_configuration_apply.worker_node]

  lifecycle {
    enabled = var.health_check
  }

  client_configuration = data.talos_client_configuration.this.client_configuration
  control_plane_nodes  = [for k, v in var.control_planes : v.private_ip]
  worker_nodes         = [for k, v in var.workers : v.private_ip]

  endpoints = local.talos_endpoints

  # These run from the tofu host against the private cluster endpoint, which it cannot reach
  skip_kubernetes_checks = true

  timeouts = {
    read = "10m"
  }
}
