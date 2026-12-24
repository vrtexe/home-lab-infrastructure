locals {
  # oci_private_key may be the PEM itself, the whole PEM base64-encoded, or just the base64 body
  oci_key_input   = trimspace(coalesce(var.oci_private_key, " "))
  oci_key_decoded = try(base64decode(local.oci_key_input), "")
  oci_private_key = (
    var.oci_private_key == null ? null :
    startswith(local.oci_key_input, "-----BEGIN") ? local.oci_key_input :
    startswith(local.oci_key_decoded, "-----BEGIN") ? local.oci_key_decoded :
    "-----BEGIN PRIVATE KEY-----\n${local.oci_key_input}\n-----END PRIVATE KEY-----\n"
  )
}

# API key auth from oci_secret.tfvars; anything left null falls back to ~/.oci/config
provider "oci" {
  tenancy_ocid        = var.tenancy_ocid
  user_ocid           = var.oci_user_ocid
  fingerprint         = var.oci_fingerprint
  private_key         = local.oci_private_key
  private_key_path    = var.oci_private_key_path == null ? null : pathexpand(var.oci_private_key_path)
  config_file_profile = var.oci_config_profile
  region              = var.oci_region
}

provider "talos" {
}

# Only renders charts locally (helm_template), so it needs no cluster access
provider "helm" {
  alias = "template"
}
