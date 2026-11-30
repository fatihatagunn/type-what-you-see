# Runtime service account (spec §10.5). No Vertex AI role, ever.

resource "google_project_iam_member" "runtime_datastore" {
  project = var.project_id
  role    = "roles/datastore.user"
  member  = google_service_account.runtime.member

  condition {
    title      = "only-${local.database == "(default)" ? "default" : local.database}-database"
    expression = local.database_condition
  }
}

resource "google_project_iam_member" "runtime_firebase_sessions" {
  project = var.project_id
  role    = var.firebase_sessions_role
  member  = google_service_account.runtime.member
}

resource "google_storage_bucket_iam_member" "runtime_files" {
  bucket = google_storage_bucket.files.name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.runtime.member
}

resource "google_secret_manager_secret_iam_member" "runtime" {
  for_each = google_secret_manager_secret.this

  secret_id = each.value.id
  role      = "roles/secretmanager.secretAccessor"
  member    = google_service_account.runtime.member
}

# Signs Firebase custom tokens for the realtime listeners (spec §7.6).
resource "google_service_account_iam_member" "runtime_self_token_creator" {
  service_account_id = google_service_account.runtime.name
  role               = "roles/iam.serviceAccountTokenCreator"
  member             = google_service_account.runtime.member
}
