terraform {
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.8"
    }
  }
}

provider "vault" {
  address      = var.vault_address
  token        = var.vault_token
  ca_cert_file = var.vault_ca_cert_file != "" ? var.vault_ca_cert_file : null
}

# Enable and mount a KV v2 secrets engine for workloads to read from.
resource "vault_mount" "secret" {
  path        = var.kv_mount_path
  type        = "kv"
  options     = { version = "2" }
  description = "KV v2 secrets engine for Nomad workloads"
}

module "nomad_vault_wi" {
  source = "../../"

  nomad_jwks_url = var.nomad_jwks_url
  jwks_ca_pem    = var.nomad_jwks_ca_pem
  kv_mount_path  = var.kv_mount_path

  # vault_namespace is omitted — namespace support is a Vault Enterprise feature.
  # Tokens are issued in the root namespace.

  depends_on = [vault_mount.secret]
}

output "jwt_auth_backend_path" {
  description = "JWT auth backend mount path."
  value       = module.nomad_vault_wi.jwt_auth_backend_path
}

output "jwt_role_name" {
  description = "JWT role name."
  value       = module.nomad_vault_wi.jwt_role_name
}

output "policy_name" {
  description = "Vault policy assigned to Nomad workload tokens."
  value       = module.nomad_vault_wi.policy_name
}
