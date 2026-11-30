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

variable "github_repository_id" {
  type = string
}

variable "environment_label" {
  description = "Read from the running service by scripts/gcp/terraform.sh."
  type        = string
  default     = ""
}

variable "mounted_secrets" {
  description = "Secrets that already have a version (spec §1.4). Add a name here after Fatih adds its value."
  type        = set(string)
  default     = []
}
