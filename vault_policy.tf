locals {
  accessor = vault_jwt_auth_backend.nomad.accessor
  ns       = "{{identity.entity.aliases.${local.accessor}.metadata.nomad_namespace}}"
  job      = "{{identity.entity.aliases.${local.accessor}.metadata.nomad_job_id}}"
  kv       = var.kv_mount_path
}

resource "vault_policy" "nomad_workload" {
  name      = var.jwt_default_policy
  namespace = var.vault_namespace
  policy    = <<-EOT
    # Read secrets scoped to this job's namespace and job ID
    path "${local.kv}/data/${local.ns}/${local.job}/*" {
      capabilities = ["read"]
    }

    path "${local.kv}/data/${local.ns}/${local.job}" {
      capabilities = ["read"]
    }

    # List only within the job's own Nomad namespace — not across all namespaces
    path "${local.kv}/metadata/${local.ns}/${local.job}/*" {
      capabilities = ["list"]
    }

    path "${local.kv}/metadata/${local.ns}/${local.job}" {
      capabilities = ["list"]
    }
  EOT
}
