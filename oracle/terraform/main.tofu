locals {
  compartment_id    = coalesce(var.compartment_ocid, var.tenancy_ocid)
  cluster_image_url = module.iso.image_data.urls.installer

  # Private IPs are fixed in cluster_data, so the endpoint is known before the VMs exist
  cluster_endpoint = "https://${values(var.cluster_data.control_planes)[0].private_ip}:6443"
}

module "iso" {
  source = "./modules/iso"
  providers = {
    talos = talos
  }

  talos_image = var.talos_image
}

module "network" {
  source = "./modules/network"

  compartment_id = local.compartment_id
  name           = var.cluster_name
  vcn_cidr       = var.vcn_cidr
  subnet_cidr    = var.subnet_cidr
  admin_cidrs    = var.admin_cidrs
}

module "vm" {
  source = "./modules/vm"

  compartment_id            = local.compartment_id
  subnet_id                 = module.network.subnet_id
  nsg_ids                   = [oci_core_network_security_group.admin.id]
  availability_domain_index = var.availability_domain_index
  cluster_name              = var.cluster_name
  talos_image               = module.iso.image_data
  import_image              = var.import_image
  cluster_data              = var.cluster_data
  console_public_key        = var.console_ssh_public_key_path == null ? null : file(pathexpand(var.console_ssh_public_key_path))
}

module "k8s" {
  source = "./modules/k8s"
  providers = {
    talos = talos
    helm  = helm.template
  }

  kubernetes_version = var.kubernetes_version
  cluster_name       = var.cluster_name
  cluster_endpoint   = local.cluster_endpoint
  cluster_image_url  = local.cluster_image_url
  install_disk       = var.cluster_data.install_disk
  control_planes     = module.vm.control_planes
  workers            = module.vm.workers
}
