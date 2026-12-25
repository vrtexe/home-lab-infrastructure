locals {
  # S3 identity => the only bucket it may touch; homelab-backups itself is created by Crossplane
  s3_identities = {
    homelab-backup     = "homelab-backups"
    homelab-tofu-state = oci_objectstorage_bucket.tofu_state.name
  }
}

data "oci_objectstorage_namespace" "this" {
  compartment_id = var.tenancy_ocid
}

resource "oci_objectstorage_bucket" "tofu_state" {
  compartment_id = local.compartment_id
  namespace      = data.oci_objectstorage_namespace.this.namespace
  name           = "homelab-tofu-state"
  access_type    = "NoPublicAccess"
  versioning     = "Enabled"

  lifecycle {
    prevent_destroy = true
  }
}

resource "oci_identity_user" "s3" {
  for_each = local.s3_identities

  compartment_id = var.tenancy_ocid
  name           = each.key
  email          = "${each.key}@vrtexe.com" # OCI requires one; no mailbox needed
  description    = "S3 access to bucket ${each.value} only"
}

resource "oci_identity_group" "s3" {
  for_each = local.s3_identities

  compartment_id = var.tenancy_ocid
  name           = each.key
  description    = "S3 access to bucket ${each.value} only"
}

resource "oci_identity_user_group_membership" "s3" {
  for_each = local.s3_identities

  user_id  = oci_identity_user.s3[each.key].id
  group_id = oci_identity_group.s3[each.key].id
}

resource "oci_identity_policy" "s3" {
  for_each = local.s3_identities

  compartment_id = var.tenancy_ocid
  name           = each.key
  description    = "S3 access to bucket ${each.value} only"
  # OBJECT_VERSION_DELETE is left out, so a leaked key cannot purge old versions
  statements = [
    "Allow group id ${oci_identity_group.s3[each.key].id} to read buckets in tenancy where target.bucket.name = '${each.value}'",
    "Allow group id ${oci_identity_group.s3[each.key].id} to manage objects in tenancy where all {target.bucket.name = '${each.value}', any {request.permission = 'OBJECT_INSPECT', request.permission = 'OBJECT_READ', request.permission = 'OBJECT_CREATE', request.permission = 'OBJECT_OVERWRITE', request.permission = 'OBJECT_DELETE'}}",
  ]
}

# The secret half is returned once and kept in the state in plain text
resource "oci_identity_customer_secret_key" "s3" {
  for_each = local.s3_identities

  user_id      = oci_identity_user.s3[each.key].id
  display_name = each.key
}

output "s3_credentials" {
  description = "S3 access key pair per identity"
  sensitive   = true
  value = {
    for name, key in oci_identity_customer_secret_key.s3 : name => {
      access_key_id     = key.id
      secret_access_key = key.key
    }
  }
}

output "s3_endpoint" {
  value = "https://${data.oci_objectstorage_namespace.this.namespace}.compat.objectstorage.${var.oci_region}.oraclecloud.com"
}
