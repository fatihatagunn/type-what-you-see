variable "project_id" {
  type = string
}

variable "project_number" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-west1"
}

variable "environment" {
  description = "production or test. Every resource name is derived from it (spec §10.4, §10.9.2)."
  type        = string

  validation {
    condition     = contains(["production", "test"], var.environment)
    error_message = "Use production or test."
  }
}

variable "deployer_account_id" {
  description = "prod-deployer or test-deployer."
  type        = string
}

variable "deployer_principal" {
  description = "Workload Identity principal set allowed to impersonate the deployer (spec §10.5)."
  type        = string
}

variable "firebase_web_config" {
  description = "Public Firebase web config (JSON), from the shared root."
  type        = string
}

variable "firebase_sessions_role" {
  description = "Custom role for session cookies, from the shared root."
  type        = string
}

variable "max_instances" {
  type = number
}

variable "environment_label" {
  description = "Owned by deploys. scripts/gcp/terraform.sh reads the running value so plans stay clean."
  type        = string
  default     = ""
}

variable "mounted_secrets" {
  description = "Secrets passed to the service. A secret is listed only once it has a version, because Cloud Run refuses a revision that references a secret without one."
  type        = set(string)
  default     = []

  validation {
    condition     = length(setsubtract(var.mounted_secrets, ["cookie-keys", "unsplash-access-key", "pexels-api-key"])) == 0
    error_message = "Unknown secret."
  }
}

variable "app_settings" {
  description = "Static app settings (spec §7.4) passed as environment variables."
  type        = map(string)
  default     = {}
}
