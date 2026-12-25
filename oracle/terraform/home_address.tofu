# The home-address CronJob on the Proxmox cluster writes the rules of this group, so none are
# defined here. They let the current home address reach the Talos and Kubernetes APIs.
resource "oci_core_network_security_group" "admin" {
  compartment_id = oci_identity_compartment.home_address.id
  vcn_id         = module.network.vcn_id
  display_name   = "${var.cluster_name}-admin"
}

# IAM has no condition for a single network security group, so this one gets its own compartment
resource "oci_identity_compartment" "home_address" {
  compartment_id = var.tenancy_ocid
  name           = "home-address"
  description    = "Holds only the network security group that the home-address job may change"
}

resource "oci_identity_user" "home_address" {
  compartment_id = var.tenancy_ocid
  name           = "home-address"
  email          = "home-address@vrtexe.com" # OCI requires one; no mailbox needed
  description    = "Changes the rules of the admin network security group only"
}

resource "oci_identity_group" "home_address" {
  compartment_id = var.tenancy_ocid
  name           = "home-address"
  description    = "Changes the rules of the admin network security group only"
}

resource "oci_identity_user_group_membership" "home_address" {
  user_id  = oci_identity_user.home_address.id
  group_id = oci_identity_group.home_address.id
}

resource "oci_identity_policy" "home_address" {
  compartment_id = var.tenancy_ocid
  name           = "home-address"
  description    = "Changes the rules of the admin network security group only"
  statements = [
    "Allow group id ${oci_identity_group.home_address.id} to manage network-security-groups in compartment id ${oci_identity_compartment.home_address.id} where any {request.permission = 'NETWORK_SECURITY_GROUP_LIST_SECURITY_RULES', request.permission = 'NETWORK_SECURITY_GROUP_UPDATE_SECURITY_RULES'}",
  ]
}

# Only the public half, so the private key never reaches the state
resource "oci_identity_api_key" "home_address" {
  user_id   = oci_identity_user.home_address.id
  key_value = var.home_address_public_key
}

output "home_address" {
  description = "Values for secret/oci/home-address in OpenBao, next to the private key"
  value = {
    key_id = "${var.tenancy_ocid}/${oci_identity_user.home_address.id}/${oci_identity_api_key.home_address.fingerprint}"
    nsg_id = oci_core_network_security_group.admin.id
  }
}
