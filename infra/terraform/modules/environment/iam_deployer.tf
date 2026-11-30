# Deployer service account, used by GitHub Actions (spec §10.5).

resource "google_service_account_iam_member" "deployer_workload_identity" {
  service_account_id = google_service_account.deployer.name
  role               = "roles/iam.workloadIdentityUser"
  member             = var.deployer_principal
}

# Cloud Build can't be scoped below the project. Builds still run only as this
# environment's build account: the deployer can act as no other account, and
# the default build accounts have no roles (shared root).
resource "google_project_iam_member" "deployer_cloudbuild" {
  project = var.project_id
  role    = "roles/cloudbuild.builds.editor"
  member  = google_service_account.deployer.member
}

resource "google_project_iam_member" "deployer_service_usage" {
  project = var.project_id
  role    = "roles/serviceusage.serviceUsageConsumer"
  member  = google_service_account.deployer.member
}

resource "google_service_account_iam_member" "deployer_acts_as_build" {
  service_account_id = google_service_account.build.name
  role               = "roles/iam.serviceAccountUser"
  member             = google_service_account.deployer.member
}

resource "google_service_account_iam_member" "deployer_acts_as_runtime" {
  service_account_id = google_service_account.runtime.name
  role               = "roles/iam.serviceAccountUser"
  member             = google_service_account.deployer.member
}

resource "google_storage_bucket_iam_member" "deployer_build_bucket" {
  bucket = google_storage_bucket.builds.name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.deployer.member
}

resource "google_artifact_registry_repository_iam_member" "deployer_writer" {
  location   = google_artifact_registry_repository.this.location
  repository = google_artifact_registry_repository.this.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.deployer.member
}

resource "google_cloud_run_v2_service_iam_member" "deployer_developer" {
  location = google_cloud_run_v2_service.this.location
  name     = google_cloud_run_v2_service.this.name
  role     = "roles/run.developer"
  member   = google_service_account.deployer.member
}

resource "google_project_iam_member" "deployer_index_admin" {
  project = var.project_id
  role    = "roles/datastore.indexAdmin"
  member  = google_service_account.deployer.member

  condition {
    title      = "only-${local.database == "(default)" ? "default" : local.database}-database"
    expression = local.database_condition
  }
}

# gcloud builds submit reads the staging bucket's metadata before uploading,
# which roles/storage.objectAdmin doesn't cover. Only buckets.get and
# buckets.list, on this bucket only.
resource "google_storage_bucket_iam_member" "deployer_build_bucket_viewer" {
  bucket = google_storage_bucket.builds.name
  role   = "roles/storage.bucketViewer"
  member = google_service_account.deployer.member
}
