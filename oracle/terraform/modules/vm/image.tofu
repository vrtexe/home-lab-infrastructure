locals {
  # e.g. talos-v1.14.2-493380ff87a0-oracle-arm64
  image_name = "talos-${var.talos_image.talos_version}-${substr(var.talos_image.schematic_id, 0, 12)}-${var.talos_image.platform}-${var.talos_image.architecture}"
  image_file = abspath("${path.root}/.data/images/${local.image_name}.qcow2")
}

data "oci_objectstorage_namespace" "this" {
  compartment_id = var.compartment_id
}

resource "oci_objectstorage_bucket" "images" {
  compartment_id = var.compartment_id
  namespace      = data.oci_objectstorage_namespace.this.namespace
  name           = "${var.cluster_name}-images"
  access_type    = "NoPublicAccess"
  storage_tier   = "Standard"
}

# OCI can only import from Object Storage, so the Image Factory qcow2 is fetched locally first.
# The file name pins version + schematic, so an existing file is reused.
resource "terraform_data" "talos_image_download" {
  triggers_replace = [var.talos_image.urls.disk_image]
  input            = local.image_file

  provisioner "local-exec" {
    command = "[ -f \"$FILE\" ] || { mkdir -p \"$(dirname \"$FILE\")\" && curl -fsSL --retry 3 -o \"$FILE.tmp\" \"$URL\" && mv \"$FILE.tmp\" \"$FILE\"; }"
    environment = {
      FILE = local.image_file
      URL  = var.talos_image.urls.disk_image
    }
  }
}

resource "oci_objectstorage_object" "talos_image" {
  namespace = data.oci_objectstorage_namespace.this.namespace
  bucket    = oci_objectstorage_bucket.images.name
  object    = "${local.image_name}.qcow2"
  # The provider stats `source` at plan time; going through terraform_data keeps it
  # unknown until the download has run
  source       = terraform_data.talos_image_download.output
  content_type = "application/x-qemu-disk"
}

resource "oci_core_image" "talos" {
  count = var.import_image ? 1 : 0

  compartment_id = var.compartment_id
  display_name   = local.image_name
  launch_mode    = "PARAVIRTUALIZED"

  image_source_details {
    source_type              = "objectStorageTuple"
    namespace_name           = data.oci_objectstorage_namespace.this.namespace
    bucket_name              = oci_objectstorage_bucket.images.name
    object_name              = oci_objectstorage_object.talos_image.object
    source_image_type        = "QCOW2"
    operating_system         = "Talos"
    operating_system_version = trimprefix(var.talos_image.talos_version, "v")
  }

  timeouts {
    create = "45m"
  }

  lifecycle {
    # Re-import when the uploaded file changes
    replace_triggered_by = [oci_objectstorage_object.talos_image]
  }
}

data "oci_core_compute_global_image_capability_schemas" "this" {}

# UEFI only: Talos is built with sd-boot and A1 shapes only boot UEFI.
# Leaving BIOS enabled is what makes Talos images drop to the UEFI shell
# (https://github.com/siderolabs/talos/issues/12557).
resource "oci_core_compute_image_capability_schema" "talos" {
  count = var.import_image ? 1 : 0

  compartment_id = var.compartment_id
  image_id       = oci_core_image.talos[0].id
  display_name   = "${local.image_name}-capabilities"

  compute_global_image_capability_schema_version_name = data.oci_core_compute_global_image_capability_schemas.this.compute_global_image_capability_schemas[0].current_version_name

  schema_data = {
    "Compute.Firmware" = jsonencode({
      descriptorType = "enumstring"
      source         = "IMAGE"
      defaultValue   = "UEFI_64"
      values         = ["UEFI_64"]
    })
  }
}

resource "oci_core_shape_management" "talos" {
  for_each = toset(var.import_image ? var.image_shapes : [])

  compartment_id = var.compartment_id
  image_id       = oci_core_image.talos[0].id
  shape_name     = each.value
}

output "image_id" {
  value = one(oci_core_image.talos[*].id)
}
