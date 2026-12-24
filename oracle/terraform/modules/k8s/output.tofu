output "talosconfig" {
  value     = data.talos_client_configuration.this.talos_config
  sensitive = true
}

# The cluster endpoint is the private IP; point the local kubeconfig at the public one
output "kubeconfig" {
  value     = replace(talos_cluster_kubeconfig.this.kubeconfig_raw, var.cluster_endpoint, local.public_api_endpoint)
  sensitive = true
}

output "kubernetes_client_configuration" {
  value = merge(talos_cluster_kubeconfig.this.kubernetes_client_configuration, {
    host = local.public_api_endpoint
  })
  sensitive = true
}
