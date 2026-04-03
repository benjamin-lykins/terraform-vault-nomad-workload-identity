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

# ── Namespaces ────────────────────────────────────────────────────────────────
# Each Vault namespace that Nomad workloads need to access requires its own
# JWT auth method instance. The module is applied once per namespace.

locals {
  # Nomad workloads that need access to Vault secrets are mapped to one of these
  # namespaces. Add or remove namespaces to match your Nomad deployments.
  namespaces = toset(["development", "staging", "production"])
}

resource "vault_namespace" "this" {
  for_each = local.namespaces
  path     = each.key
}

# ── KV secrets engines ────────────────────────────────────────────────────────
# Each namespace gets its own KV v2 mount. The default policy created by the
# module scopes access to paths under the job's Nomad namespace and job ID,
# e.g. secret/data/<nomad_namespace>/<nomad_job_id>/*.

resource "vault_mount" "secret" {
  for_each    = local.namespaces
  namespace   = each.key
  path        = "secret"
  type        = "kv"
  options     = { version = "2" }
  description = "KV v2 secrets engine for Nomad workloads in the ${each.key} namespace"

  depends_on = [vault_namespace.this]
}

# ── Workload identity module per namespace ────────────────────────────────────
# Each namespace needs a separate JWT auth backend. Vault Enterprise does not
# replicate JWT auth methods across namespaces automatically.
#
# The `local = true` flag on the JWT backend means it is cluster-local and will
# NOT be replicated to Vault performance secondaries. This is intentional for
# workload identity — each cluster validates its own Nomad JWTs.

module "nomad_vault_wi" {
  for_each = vault_namespace.this

  source = "../../"

  nomad_jwks_url  = "http://<nomad-address>:4646/.well-known/jwks.json"
  vault_namespace = each.value.path

  # jwks_ca_pem = file("path/to/ca.pem")  # Uncomment if Nomad uses a private CA
}

# ── Outputs ───────────────────────────────────────────────────────────────────
output "jwt_auth_backend_paths" {
  description = "JWT auth backend mount path per Vault namespace."
  value       = { for ns, mod in module.nomad_vault_wi : ns => mod.jwt_auth_backend_path }
}

output "policy_names" {
  description = "Vault policy name per namespace."
  value       = { for ns, mod in module.nomad_vault_wi : ns => mod.policy_name }
}
