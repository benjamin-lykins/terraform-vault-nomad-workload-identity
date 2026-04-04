# Unit tests for terraform-vault-nomad-workload-identity
# Uses mock_provider so no real Vault instance is required (Terraform >= 1.7).

mock_provider "vault" {}

# Required variable for all runs unless overridden.
variables {
  nomad_jwks_url = "http://nomad.example.com:4646/.well-known/jwks.json"
}

# ── Default configuration ─────────────────────────────────────────────────────

run "default_jwt_backend" {
  command = plan

  assert {
    condition     = vault_jwt_auth_backend.nomad.path == "jwt-nomad"
    error_message = "JWT auth backend should mount at the default path 'jwt-nomad'"
  }

  assert {
    condition     = vault_jwt_auth_backend.nomad.jwks_url == "http://nomad.example.com:4646/.well-known/jwks.json"
    error_message = "JWT backend JWKS URL must match the provided nomad_jwks_url"
  }

  assert {
    condition     = vault_jwt_auth_backend.nomad.default_role == "nomad-workloads"
    error_message = "JWT backend default role should be 'nomad-workloads'"
  }

  assert {
    condition     = vault_jwt_auth_backend.nomad.local == true
    error_message = "JWT backend must be local (not replicated to performance secondaries)"
  }
}

run "default_role" {
  command = plan

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.role_name == "nomad-workloads"
    error_message = "JWT role name should be the default 'nomad-workloads'"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.role_type == "jwt"
    error_message = "JWT role type must be 'jwt'"
  }

  assert {
    condition     = contains(vault_jwt_auth_backend_role.nomad_workload.bound_audiences, "vault.io")
    error_message = "Role must bind the default audience 'vault.io'"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.user_claim == "/nomad_job_id"
    error_message = "user_claim must be '/nomad_job_id'"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.user_claim_json_pointer == true
    error_message = "user_claim_json_pointer must be true since user_claim uses a JSON pointer"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.token_type == "service"
    error_message = "Token type must be 'service'"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.token_period == 3600
    error_message = "Default token TTL should be 3600 seconds"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.token_explicit_max_ttl == 0
    error_message = "token_explicit_max_ttl must be 0 to allow Nomad to renew tokens"
  }
}

run "default_policy" {
  # command = apply so that vault_jwt_auth_backend.nomad.accessor is assigned a
  # mock value, making vault_policy.nomad_workload.policy fully known and
  # assertable. mock_provider ensures no real API calls are made.
  command = apply

  assert {
    condition     = vault_policy.nomad_workload.name == "nomad-workloads"
    error_message = "Policy name should be the default 'nomad-workloads'"
  }

  assert {
    condition     = strcontains(vault_policy.nomad_workload.policy, "secret/data/")
    error_message = "Policy must grant access to secret/data/ paths"
  }

  assert {
    condition     = strcontains(vault_policy.nomad_workload.policy, "secret/metadata/")
    error_message = "Policy must grant list access to secret/metadata/ paths"
  }

  # Ensure the overly-broad list path is not present
  assert {
    condition     = !strcontains(vault_policy.nomad_workload.policy, "secret/metadata/*\"")
    error_message = "Policy must not grant list access to all secret/metadata/* paths — list must be scoped to the job's namespace"
  }
}

run "custom_kv_mount_path" {
  command = apply

  variables {
    kv_mount_path = "kv-v2"
  }

  assert {
    condition     = strcontains(vault_policy.nomad_workload.policy, "kv-v2/data/")
    error_message = "Policy paths must use the custom kv_mount_path"
  }

  assert {
    condition     = !strcontains(vault_policy.nomad_workload.policy, "secret/data/")
    error_message = "Policy must not reference the default 'secret' mount when a custom path is set"
  }
}

# ── Custom configuration ──────────────────────────────────────────────────────

run "custom_jwt_auth_path" {
  command = plan

  variables {
    jwt_auth_path = "jwt/my-nomad-cluster"
  }

  assert {
    condition     = vault_jwt_auth_backend.nomad.path == "jwt/my-nomad-cluster"
    error_message = "JWT backend should mount at the custom path"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.backend == "jwt/my-nomad-cluster"
    error_message = "JWT role must reference the custom backend path"
  }
}

run "custom_role_and_policy_names" {
  command = plan

  variables {
    jwt_default_role   = "my-nomad-role"
    jwt_default_policy = "my-nomad-policy"
  }

  assert {
    condition     = vault_jwt_auth_backend.nomad.default_role == "my-nomad-role"
    error_message = "JWT backend default_role must reflect the custom role name"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.role_name == "my-nomad-role"
    error_message = "Role name must match the custom jwt_default_role"
  }

  assert {
    condition     = contains(vault_jwt_auth_backend_role.nomad_workload.token_policies, "my-nomad-policy")
    error_message = "Token policies must include the custom policy name"
  }

  assert {
    condition     = vault_policy.nomad_workload.name == "my-nomad-policy"
    error_message = "Policy resource name must match the custom jwt_default_policy"
  }
}

run "custom_token_period" {
  command = plan

  variables {
    token_period = 7200
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.token_period == 7200
    error_message = "Token period must reflect the custom token_period"
  }
}

run "custom_audience" {
  command = plan

  variables {
    audience = "my-vault-cluster"
  }

  assert {
    condition     = contains(vault_jwt_auth_backend_role.nomad_workload.bound_audiences, "my-vault-cluster")
    error_message = "Role must bind the custom audience"
  }
}

run "vault_namespace_propagates" {
  command = plan

  variables {
    vault_namespace = "production"
  }

  assert {
    condition     = vault_jwt_auth_backend.nomad.namespace == "production"
    error_message = "JWT backend namespace must match the provided vault_namespace"
  }

  assert {
    condition     = vault_jwt_auth_backend_role.nomad_workload.namespace == "production"
    error_message = "JWT role namespace must match the provided vault_namespace"
  }

  assert {
    condition     = vault_policy.nomad_workload.namespace == "production"
    error_message = "Vault policy namespace must match the provided vault_namespace"
  }
}

run "jwks_ca_pem_empty_string_becomes_null" {
  command = plan

  # Default value of jwks_ca_pem is "" — the module should pass null to the
  # provider so Vault uses its default trust store.
  assert {
    condition     = vault_jwt_auth_backend.nomad.jwks_ca_pem == null
    error_message = "An empty jwks_ca_pem should result in null being passed to the JWT backend"
  }
}

run "jwks_ca_pem_value_is_forwarded" {
  command = plan

  variables {
    jwks_ca_pem = "-----BEGIN CERTIFICATE-----\nMIIFake\n-----END CERTIFICATE-----\n"
  }

  assert {
    condition     = vault_jwt_auth_backend.nomad.jwks_ca_pem != null
    error_message = "A non-empty jwks_ca_pem should be passed through to the JWT backend"
  }
}

run "claim_mappings_include_required_fields" {
  command = plan

  assert {
    condition = alltrue([
      lookup(vault_jwt_auth_backend_role.nomad_workload.claim_mappings, "nomad_namespace", null) == "nomad_namespace",
      lookup(vault_jwt_auth_backend_role.nomad_workload.claim_mappings, "nomad_job_id", null) == "nomad_job_id",
      lookup(vault_jwt_auth_backend_role.nomad_workload.claim_mappings, "nomad_task", null) == "nomad_task",
      lookup(vault_jwt_auth_backend_role.nomad_workload.claim_mappings, "vault_namespace", null) == "vault_namespace",
    ])
    error_message = "claim_mappings must include nomad_namespace, nomad_job_id, nomad_task, and vault_namespace"
  }
}
