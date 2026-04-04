# terraform-vault-nomad-workload-identity

Configures Vault JWT authentication for Nomad workloads using [Nomad Workload Identity](https://developer.hashicorp.com/nomad/docs/concepts/workload-identity) and Vault's [JWT auth method](https://developer.hashicorp.com/vault/docs/auth/jwt).

When a Nomad job is configured with a workload identity, Nomad issues a signed JWT to each task. This module configures the Vault side so those JWTs can be exchanged for Vault tokens — allowing tasks to read secrets from Vault without static tokens. 

## How it works

1. A **JWT auth backend** is mounted in Vault pointed at Nomad's JWKS endpoint. Vault uses this to validate JWTs issued by Nomad.
2. A **JWT role** is created that maps claims from the Nomad JWT (`nomad_namespace`, `nomad_job_id`, `nomad_task`, `vault_namespace`) into entity alias metadata on the resulting Vault token.
3. A **Vault policy** is created that uses those entity alias metadata values as path templates, scoping each token to secrets under its own Nomad namespace and job ID:
   ```
   secret/data/<nomad_namespace>/<nomad_job_id>/*
   ```

The JWT auth backend is created with `local = true`, meaning it is **cluster-local and not replicated to Vault performance secondaries**. This is intentional — each cluster validates its own Nomad JWTs independently.

## Requirements

| Name | Version |
|------|---------|
| Terraform | >= 1.7.0 |
| hashicorp/vault | ~> 5.8 |

## Usage

### Non-enterprise Vault

```hcl
provider "vault" {
  address = "http://<vault-address>:8200"
}

module "nomad_vault_wi" {
  source = "path/to/terraform-vault-nomad-workload-identity"

  nomad_jwks_url = "http://<nomad-address>:4646/.well-known/jwks.json"
  # vault_namespace is omitted — tokens are issued in the root namespace
}
```

See the full [non-enterprise example](./examples/non-enterprise/).

### Enterprise Vault (with namespaces)

Each Vault namespace that Nomad workloads need to authenticate into requires its own JWT auth method instance. Apply the module once per namespace using `for_each`:

```hcl
provider "vault" {
  address = "http://<vault-address>:8200"
}

locals {
  namespaces = toset(["development", "staging", "production"])
}

resource "vault_namespace" "this" {
  for_each = local.namespaces
  path     = each.key
}

module "nomad_vault_wi" {
  for_each = vault_namespace.this

  source = "path/to/terraform-vault-nomad-workload-identity"

  nomad_jwks_url  = "http://<nomad-address>:4646/.well-known/jwks.json"
  vault_namespace = each.value.path
}
```

Nomad jobs must include `vault { namespace = "<namespace>" }` for the `vault_namespace` claim to be present in the JWT. Without it, the token will be issued in the root namespace.

See the full [enterprise example](./examples/enterprise/).

## Variables

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| `nomad_jwks_url` | URL for the Nomad JWKS endpoint | `string` | — | yes |
| `jwt_auth_path` | Mount path for the JWT auth method in Vault | `string` | `"jwt-nomad"` | no |
| `audience` | Expected `aud` claim in JWTs issued by Nomad | `string` | `"vault.io"` | no |
| `jwks_ca_pem` | PEM-encoded CA cert for the Nomad JWKS endpoint | `string` | `""` | no |
| `jwt_default_role` | Name of the JWT role created for Nomad workloads | `string` | `"nomad-workloads"` | no |
| `jwt_default_policy` | Name of the Vault policy assigned to issued tokens | `string` | `"nomad-workloads"` | no |
| `jwt_supported_algs` | JWT signing algorithms to accept | `list(string)` | `["RS256", "EdDSA"]` | no |
| `token_period` | Periodic token renewal window in seconds; Nomad renews before each boundary — this is `token_period` not a hard TTL | `number` | `3600` | no |
| `vault_namespace` | Vault namespace to create resources in (enterprise only) | `string` | `null` | no |
| `kv_mount_path` | Mount path of the KV v2 secrets engine workloads will read from | `string` | `"secret"` | no |

## Outputs

| Name | Description |
|------|-------------|
| `jwt_auth_backend_path` | Mount path of the JWT auth backend |
| `jwt_auth_backend_accessor` | Accessor of the JWT auth backend (used in policy templates) |
| `jwt_role_name` | Name of the JWT role |
| `policy_name` | Name of the Vault policy assigned to workload tokens |

## Running tests

Tests use `mock_provider` and do not make real API calls, but Terraform still needs the provider plugin downloaded to resolve the schema. Run `init` before `test`:

```bash
terraform init
terraform test
```

## Notes

- **`local = true`** on the JWT backend means it is cluster-local and will not be replicated to Vault performance secondaries. If your Nomad workloads need to authenticate to secondary clusters, you must apply this module against each cluster separately.
- **Namespace support** (`vault_namespace`) is a Vault Enterprise feature. Leave it unset (`null`) on Vault OSS — resources are created in the root namespace.
- The **default policy** scopes read access to `secret/data/<nomad_namespace>/<nomad_job_id>/*` using entity alias metadata. This requires secrets to be organized by Nomad namespace and job ID. Adjust the policy template if your secret layout differs.
- `jwks_ca_pem` is only needed when Nomad's API TLS certificate is signed by a CA not in Vault's default trust store (e.g. a private CA).
- The Nomad job must configure `vault { audience = "vault.io" }` (or the custom `audience` value) for the JWT `aud` claim to match.
