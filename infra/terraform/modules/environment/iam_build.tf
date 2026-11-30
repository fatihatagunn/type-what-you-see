# Build service account (spec §10.5). Logs go to the build bucket, so no
# logging role is needed.

resource "google_artifact_registry_repository_iam_member" "build_writer" {
  location   = google_artifact_registry_repository.this.location
  repository = google_artifact_registry_repository.this.name
  role       = "roles/artifactregistry.writer"
  member     = google_service_account.build.member
}

resource "google_storage_bucket_iam_member" "build_bucket" {
  bucket = google_storage_bucket.builds.name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.build.member
}

# Cloud Build checks that the build account can read the source and log
# bucket's metadata, which roles/storage.objectAdmin doesn't cover.
resource "google_storage_bucket_iam_member" "build_bucket_viewer" {
  bucket = google_storage_bucket.builds.name
  role   = "roles/storage.bucketViewer"
  member = google_service_account.build.member
}
