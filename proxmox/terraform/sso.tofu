resource "proxmox_realm_openid" "keycloak" {
  realm      = "keycloak"
  comment    = "Keycloak"
  issuer_url = "https://auth.cloud.vrtexe.com/realms/homelab"
  client_id  = "proxmox"
  client_key = var.proxmox_oidc_client_secret

  username_claim = "username"
  autocreate     = true

  scopes            = "openid email profile groups"
  groups_claim      = "groups"
  groups_autocreate = false
  groups_overwrite  = true
}

# PVE appends "-<realm>" to the group names it reads from the token
resource "proxmox_virtual_environment_group" "keycloak_admins" {
  group_id = "admins-${proxmox_realm_openid.keycloak.realm}"
  comment  = "Keycloak group admins"
}

resource "proxmox_acl" "keycloak_admins" {
  path      = "/"
  group_id  = proxmox_virtual_environment_group.keycloak_admins.group_id
  role_id   = "Administrator"
  propagate = true
}
