# Firebase is shared by both environments: one Firebase project, one web app and
# one Google sign-in setup (spec §10.1). Google sign-in itself is enabled by
# Fatih in the console, so the project isn't upgraded to Identity Platform.

resource "google_firebase_project" "this" {
  provider = google-beta

  project = var.project_id

  depends_on = [google_project_service.this]
}

resource "google_firebase_web_app" "this" {
  provider = google-beta

  project      = var.project_id
  display_name = "Type What You See"

  # Removing the app from Terraform must not delete it: both environments use it.
  deletion_policy = "ABANDON"

  depends_on = [google_firebase_project.this]
}

data "google_firebase_web_app_config" "this" {
  provider = google-beta

  project    = var.project_id
  web_app_id = google_firebase_web_app.this.app_id
}
