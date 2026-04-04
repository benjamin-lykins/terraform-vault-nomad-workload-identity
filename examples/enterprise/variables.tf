variable "vault_address" {
  description = "Address of the Vault server."
  type        = string
}

variable "vault_token" {
  description = "Vault token used to authenticate. Can also be set via the VAULT_TOKEN environment variable."
  type        = string
  sensitive   = true
  default     = null
}

variable "vault_ca_cert_file" {
  description = "Path to a PEM-encoded CA certificate file for verifying Vault's TLS certificate. Leave empty to use the system trust store."
  type        = string
  default     = ""
}

variable "nomad_jwks_url" {
  description = "URL of the Nomad JWKS endpoint, e.g. http://<nomad-address>:4646/.well-known/jwks.json"
  type        = string
}

variable "nomad_jwks_ca_pem" {
  description = "PEM-encoded CA certificate for the Nomad JWKS endpoint. Required only if Nomad uses a private CA not trusted by Vault."
  type        = string
  default     = ""
}

variable "vault_namespaces" {
  description = "Child Vault namespaces to configure workload identity for. Each namespace must already exist in Vault. The root namespace is always configured regardless of this list."
  type        = list(string)
  default     = []
}

variable "kv_mount_path" {
  description = "Mount path for the KV v2 secrets engine. Applied consistently across the root and all child namespaces."
  type        = string
  default     = "secret"
}
