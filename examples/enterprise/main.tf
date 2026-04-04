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

# ── Root namespace ────────────────────────────────────────────────────────────
# The root namespace is special in Vault Enterprise — it is targeted by leaving
# vault_namespace unset (null). It cannot be looked up via data.vault_namespace
# and must be a separate module block from the child namespace for_each below.

resource "vault_mount" "root_secret" {
  path        = var.kv_mount_path
  type        = "kv"
  options     = { version = "2" }
  description = "KV v2 secrets engine for Nomad workloads in the root namespace"
}

module "nomad_vault_wi_root" {
  source = "../../"

  nomad_jwks_url = var.nomad_jwks_url
  jwks_ca_pem    = var.nomad_jwks_ca_pem
  kv_mount_path  = var.kv_mount_path
  # vault_namespace is omitted — targets root namespace

  depends_on = [vault_mount.root_secret]
}

# ── Child namespaces ──────────────────────────────────────────────────────────
# Each Vault namespace that Nomad workloads need to access requires its own
# JWT auth method instance. The module is applied once per namespace.
#
# The `local = true` flag on the JWT backend means it is cluster-local and will
# NOT be replicated to Vault performance secondaries. This is intentional for
# workload identity — each cluster validates its own Nomad JWTs.

locals {
  namespaces = toset(var.vault_namespaces)
}

data "vault_namespace" "this" {
  for_each = local.namespaces
  path     = each.key
}

resource "vault_mount" "secret" {
  for_each    = local.namespaces
  namespace   = each.key
  path        = var.kv_mount_path
  type        = "kv"
  options     = { version = "2" }
  description = "KV v2 secrets engine for Nomad workloads in the ${each.key} namespace"

  depends_on = [data.vault_namespace.this]
}

module "nomad_vault_wi" {
  for_each = data.vault_namespace.this

  source = "../../"

  nomad_jwks_url  = var.nomad_jwks_url
  jwks_ca_pem     = var.nomad_jwks_ca_pem
  vault_namespace = each.value.path
  kv_mount_path   = var.kv_mount_path

  depends_on = [vault_mount.secret]
}

# ── Outputs ───────────────────────────────────────────────────────────────────
output "root_jwt_auth_backend_path" {
  description = "JWT auth backend mount path in the root namespace."
  value       = module.nomad_vault_wi_root.jwt_auth_backend_path
}

output "root_policy_name" {
  description = "Vault policy name assigned to tokens issued in the root namespace."
  value       = module.nomad_vault_wi_root.policy_name
}

output "jwt_auth_backend_paths" {
  description = "JWT auth backend mount path per child Vault namespace."
  value       = { for ns, mod in module.nomad_vault_wi : ns => mod.jwt_auth_backend_path }
}

output "policy_names" {
  description = "Vault policy name per child namespace."
  value       = { for ns, mod in module.nomad_vault_wi : ns => mod.policy_name }
}
