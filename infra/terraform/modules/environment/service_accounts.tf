resource "google_service_account" "runtime" {
  account_id   = local.runtime_account
  display_name = "Runtime (${var.environment})"
  description  = "Cloud Run runtime for ${local.service}. No Vertex AI permission (spec §1.3)."
}

resource "google_service_account" "build" {
  account_id   = local.build_account
  display_name = "Cloud Build (${var.environment})"
  description  = "Builds images for ${local.service}."
}

resource "google_service_account" "deployer" {
  account_id   = var.deployer_account_id
  display_name = "GitHub Actions deployer (${var.environment})"
  description  = "Used by GitHub Actions through Workload Identity Federation. Deploys ${local.service} only."
}
