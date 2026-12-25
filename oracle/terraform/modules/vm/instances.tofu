data "oci_identity_availability_domains" "this" {
  compartment_id = var.compartment_id
}

locals {
  availability_domain = data.oci_identity_availability_domains.this.availability_domains[var.availability_domain_index].name

  nodes = merge(
    { for k, v in var.cluster_data.control_planes : k => merge(v, { role = "control-plane" }) },
    { for k, v in var.cluster_data.workers : k => merge(v, { role = "worker" }) },
  )
}

resource "oci_core_instance" "node" {
  for_each   = local.nodes
  depends_on = [oci_core_compute_image_capability_schema.talos, oci_core_shape_management.talos]

  compartment_id      = var.compartment_id
  availability_domain = local.availability_domain
  display_name        = each.value.name_vm
  shape               = var.cluster_data.shape

  shape_config {
    ocpus         = coalesce(each.value.ocpus, var.cluster_data.ocpus)
    memory_in_gbs = coalesce(each.value.memory, var.cluster_data.memory)
  }

  source_details {
    source_type             = "image"
    source_id               = one(oci_core_image.talos[*].id)
    boot_volume_size_in_gbs = coalesce(each.value.disk, var.cluster_data.disk)
  }

  create_vnic_details {
    subnet_id        = var.subnet_id
    nsg_ids          = var.nsg_ids
    assign_public_ip = true
    private_ip       = each.value.private_ip
    hostname_label   = each.value.name
  }

  # No user_data: Talos boots into maintenance mode and the k8s module pushes the
  # config over the Talos API, so cluster secrets never land in instance metadata.

  freeform_tags = {
    cluster = var.cluster_name
    role    = each.value.role
  }

  lifecycle {
    # Talos upgrades go through `talosctl upgrade`; a new image must not recreate nodes
    ignore_changes = [source_details[0].source_id]
  }
}

output "control_planes" {
  value = {
    for k, v in var.cluster_data.control_planes : k => {
      name       = v.name
      private_ip = oci_core_instance.node[k].private_ip
      public_ip  = oci_core_instance.node[k].public_ip
    }
  }
}

output "workers" {
  value = {
    for k, v in var.cluster_data.workers : k => {
      name       = v.name
      private_ip = oci_core_instance.node[k].private_ip
      public_ip  = oci_core_instance.node[k].public_ip
    }
  }
}

# Serial/VNC console access (Talos has no SSH); only created when a public key is given
resource "oci_core_instance_console_connection" "node" {
  for_each = var.console_public_key == null ? {} : oci_core_instance.node

  instance_id = each.value.id
  public_key  = var.console_public_key
}

output "console_connections" {
  value = {
    for k, v in oci_core_instance_console_connection.node : k => {
      serial = v.connection_string
      vnc    = v.vnc_connection_string
    }
  }
}
