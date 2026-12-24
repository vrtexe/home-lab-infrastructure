data "talos_machine_configuration" "control_plane" {
  cluster_name       = var.cluster_name
  cluster_endpoint   = var.cluster_endpoint
  machine_type       = "controlplane"
  machine_secrets    = talos_machine_secrets.this.machine_secrets
  kubernetes_version = var.kubernetes_version
}

resource "talos_machine_configuration_apply" "control_plane" {
  depends_on                  = [data.helm_template.cilium]
  client_configuration        = talos_machine_secrets.this.client_configuration
  machine_configuration_input = data.talos_machine_configuration.control_plane.machine_configuration
  for_each                    = var.control_planes
  node                        = each.value.private_ip
  endpoint                    = each.value.public_ip

  lifecycle {
    # The Cilium manifest: Helm generates new certificates on every render
    ignore_changes = [config_patches[1]]
  }

  config_patches = [
    templatefile("${path.module}/templates/control_plane_config.tftpl", {
      install_disk  = var.install_disk
      install_image = var.cluster_image_url
      public_ip     = each.value.public_ip
      # Without workers the control plane has to run the workloads itself
      allow_scheduling = length(var.workers) == 0
    }),
    yamlencode({
      cluster = {
        inlineManifests = [
          {
            name     = "cilium-cni"
            contents = data.helm_template.cilium.manifest
          }
        ]
      }
    })
  ]
}
