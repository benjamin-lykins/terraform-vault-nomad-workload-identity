variable "audience" {
  description = "The expected audience claim in the JWT. This should match the `aud` claim in the tokens issued by Nomad."
  type        = string
  default     = "vault.io"
}

variable "jwt_auth_path" {
  description = "The path where the JWT auth method will be mounted in Vault."
  type        = string
  default     = "jwt-nomad"
}

variable "jwks_ca_pem" {
  description = "The PEM-encoded CA certificate for the JWKS endpoint. Required if the Nomad JWKS endpoint uses TLS with a certificate not trusted by Vault's default trust store."
  type        = string
  default     = ""
}

variable "jwt_default_policy" {
  description = "The default Vault policy to assign to tokens issued by this auth method."
  type        = string
  default     = "nomad-workloads"
}

variable "jwt_default_role" {
  description = "The default role to assign to tokens issued by this auth method."
  type        = string
  default     = "nomad-workloads"
}

variable "jwt_supported_algs" {
  description = "The list of supported JWT signing algorithms."
  type        = list(string)
  default     = ["RS256", "EdDSA"]
}

variable "nomad_jwks_url" {
  description = "The URL for the Nomad JWKS endpoint."
  type        = string
}

variable "token_period" {
  description = "The renewal period for tokens in seconds. Nomad renews the token before each period boundary, keeping it valid for the lifetime of the allocation. This sets token_period on the JWT role, which creates a periodic token — not a hard TTL."
  type        = number
  default     = 3600
}

variable "vault_namespace" {
  description = "The Vault namespace to use, if using Vault Enterprise with namespaces."
  type        = string
  default     = null
}

variable "kv_mount_path" {
  description = "Mount path of the KV v2 secrets engine that workloads will read from. Must match the path used when mounting the secrets engine."
  type        = string
  default     = "secret"
}
