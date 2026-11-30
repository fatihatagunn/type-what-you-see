# Workload Identity Federation for GitHub Actions (spec §10.5). Only workflows
# from this repository, identified by its numeric ID, can use the pool. Which
# workflow may impersonate which deployer is decided by the bindings in the
# production and test roots.

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"
  description               = "GitHub Actions workflows of the type-what-you-see repository"

  # Deleting the pool breaks every deploy, and a deleted ID stays reserved for 30 days.
  deletion_policy = "PREVENT"

  depends_on = [google_project_service.this]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub OIDC"
  deletion_policy                    = "PREVENT"

  attribute_mapping = {
    "google.subject"          = "assertion.sub"
    "attribute.repository_id" = "assertion.repository_id"
    "attribute.repo_ref"      = "assertion.repository_id + '@' + assertion.ref"
    "attribute.ref"           = "assertion.ref"
    "attribute.event_name"    = "assertion.event_name"
    "attribute.workflow_ref"  = "assertion.workflow_ref"
  }

  attribute_condition = "assertion.repository_id == '${var.github_repository_id}'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}
