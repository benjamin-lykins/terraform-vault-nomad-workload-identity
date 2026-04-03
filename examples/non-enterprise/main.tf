terraform {
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.8"
    }
  }
}

# Configure the Vault provider. Supply the token via the VAULT_TOKEN environment
# variable rather than hardcoding it.
provider "vault" {
  address = "http://<vault-address>:8200"
  # token = var.vault_token  # Or set VAULT_TOKEN in your environment
  # ca_cert_file = "path/to/ca.crt"  # Uncomment if Vault uses a private CA
}

# Enable and mount a KV v2 secrets engine for workloads to read from.
resource "vault_mount" "secret" {
  path        = "secret"
  type        = "kv"
  options     = { version = "2" }
  description = "KV v2 secrets engine for Nomad workloads"
}

module "nomad_vault_wi" {
  source = "../../"

  nomad_jwks_url = "http://<nomad-address>:4646/.well-known/jwks.json"
  # jwks_ca_pem = file("path/to/ca.pem")  # Uncomment if Nomad uses a private CA

  # vault_namespace is omitted — namespace support is a Vault Enterprise feature.
  # Tokens are issued in the root namespace.
}

output "jwt_auth_backend_path" {
  value = module.nomad_vault_wi.jwt_auth_backend_path
}

output "jwt_role_name" {
  value = module.nomad_vault_wi.jwt_role_name
}
