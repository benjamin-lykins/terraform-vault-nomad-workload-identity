output "jwt_auth_backend_path" {
  description = "Mount path of the JWT auth backend in Vault."
  value       = vault_jwt_auth_backend.nomad.path
}

output "jwt_auth_backend_accessor" {
  description = "Accessor of the JWT auth backend. Used in policy templates to reference entity alias metadata."
  value       = vault_jwt_auth_backend.nomad.accessor
}

output "jwt_role_name" {
  description = "Name of the JWT auth backend role created for Nomad workloads."
  value       = vault_jwt_auth_backend_role.nomad_workload.role_name
}

output "policy_name" {
  description = "Name of the Vault policy assigned to tokens issued by this auth method."
  value       = vault_policy.nomad_workload.name
}
