
resource "vault_jwt_auth_backend" "nomad" {
  path      = var.jwt_auth_path
  namespace = var.vault_namespace
  jwks_url  = var.nomad_jwks_url
  # jwks_ca_pem is only needed if the Nomad JWKS endpoint uses TLS with a
  # certificate not trusted by Vault's default trust store (e.g. a private CA).
  jwks_ca_pem        = var.jwks_ca_pem != "" ? var.jwks_ca_pem : null
  jwt_supported_algs = var.jwt_supported_algs
  default_role       = var.jwt_default_role
  # local = true keeps this auth method cluster-local and prevents it from
  # replicating to Vault performance secondaries. Each cluster should validate
  # its own Nomad JWTs independently.
  local = true
}

resource "vault_jwt_auth_backend_role" "nomad_workload" {
  namespace = var.vault_namespace
  backend   = vault_jwt_auth_backend.nomad.path
  role_name = var.jwt_default_role
  role_type = "jwt"

  bound_audiences = [var.audience]

  user_claim              = "/nomad_job_id"
  user_claim_json_pointer = true
  claim_mappings = {
    nomad_namespace = "nomad_namespace"
    nomad_job_id    = "nomad_job_id"
    nomad_task      = "nomad_task"
    vault_namespace = "vault_namespace"
  }
  token_type   = "service"
  token_policies = [var.jwt_default_policy]
  # token_period makes this a periodic token. Nomad renews the token before each
  # period boundary, so tokens remain valid for the lifetime of the allocation.
  # token_explicit_max_ttl = 0 means no hard upper bound on total lifetime.
  token_period           = var.token_period
  token_explicit_max_ttl = 0
}
