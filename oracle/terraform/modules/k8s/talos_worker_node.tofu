data "talos_machine_configuration" "worker_node" {
  cluster_name       = var.cluster_name
  cluster_endpoint   = var.cluster_endpoint
  machine_type       = "worker"
  machine_secrets    = talos_machine_secrets.this.machine_secrets
  kubernetes_version = var.kubernetes_version
}

resource "talos_machine_configuration_apply" "worker_node" {
  client_configuration        = talos_machine_secrets.this.client_configuration
  machine_configuration_input = data.talos_machine_configuration.worker_node.machine_configuration
  for_each                    = var.workers
  node                        = each.value.private_ip
  endpoint                    = each.value.public_ip
  config_patches = [
    templatefile("${path.module}/templates/worker_node_config.tftpl", {
      install_disk  = var.install_disk
      install_image = var.cluster_image_url
      public_ip     = each.value.public_ip
    })
  ]
}
