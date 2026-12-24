resource "helm_release" "fluxcd" {
  name       = var.flux_config.name
  repository = var.flux_config.repository
  version    = var.flux_config.version

  chart            = var.flux_config.chart
  namespace        = var.flux_config.namespace
  create_namespace = true

  values = [
    yamlencode(var.flux_config.values)
  ]
}

resource "helm_release" "flux_sync" {
  depends_on = [helm_release.fluxcd]

  name       = var.flux_sync_config.name
  repository = var.flux_sync_config.repository
  version    = var.flux_sync_config.version

  chart            = var.flux_sync_config.chart
  namespace        = var.flux_config.namespace
  create_namespace = false

  values = [
    file("${path.module}/templates/flux-sync-values.yaml"),
    yamlencode({
      secret = {
        data = {
          password = var.flux_git_token
        }
      }
    }),
    yamlencode(var.flux_sync_config.values)
  ]
}
