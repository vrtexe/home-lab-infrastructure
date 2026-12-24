terraform {
  required_providers {
    desec = {
      source  = "Valodim/desec"
      version = "~> 0.6.0"
    }
  }
}

variable "desec_token" {
  description = "deSEC API token"
  type        = string
  sensitive   = true
}

variable "domain" {
  description = "Delegated zone hosted in deSEC"
  type        = string
  default     = "cloud.vrtexe.com"
}

variable "oci_public_ip" {
  description = "Public IPv4 of the OCI edge cluster"
  type        = string
  default     = "92.5.182.161"
}

provider "desec" {
  api_token = var.desec_token
}

resource "desec_rrset" "headscale_a" {
  domain  = var.domain
  subname = "headscale"
  type    = "A"
  ttl     = 3600
  records = [var.oci_public_ip]
}

resource "desec_rrset" "auth_a" {
  domain  = var.domain
  subname = "auth"
  type    = "A"
  ttl     = 3600
  records = [var.oci_public_ip]
}
