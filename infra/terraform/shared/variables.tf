variable "project_id" {
  description = "The app project (spec §2.5)."
  type        = string
}

variable "region" {
  description = "Region for regional resources."
  type        = string
  default     = "europe-west1"
}

variable "github_repository_id" {
  description = "Numeric GitHub repository ID. It survives renames and can't be re-registered by someone else (spec §10.5)."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.github_repository_id))
    error_message = "Use the numeric repository ID, not owner/name."
  }
}

variable "project_number" {
  description = "Numeric project number, used in Workload Identity principal names. A variable, not a data source, because reading it needs the Cloud Resource Manager API that this root enables."
  type        = string
}
