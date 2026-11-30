# Default service accounts (spec §10.5).
#
# Since 2024, new projects run Cloud Build as the Compute Engine default service
# account unless a build names another one, and that account received Editor
# automatically when the Compute API was enabled. A deployer with
# roles/cloudbuild.builds.editor could submit a build without
# --service-account and get Editor on the whole project, including the other
# environment's data and the Terraform state.
#
# Nothing in this project uses either default account: every build runs as an
# environment's own build account and every service as its own runtime account.
# Removing the grants makes a build without --service-account fail instead.

resource "google_project_iam_member_remove" "compute_default_editor" {
  project = var.project_id
  role    = "roles/editor"
  member  = "serviceAccount:${var.project_number}-compute@developer.gserviceaccount.com"
}

# The legacy Cloud Build account still exists with roles/cloudbuild.builds.builder,
# which can create, overwrite and delete objects in every bucket of the project.
resource "google_project_iam_member_remove" "legacy_cloudbuild_builder" {
  project = var.project_id
  role    = "roles/cloudbuild.builds.builder"
  member  = "serviceAccount:${var.project_number}@cloudbuild.gserviceaccount.com"
}
