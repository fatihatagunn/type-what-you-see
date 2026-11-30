locals {
  # Spec §10.3. Vertex AI (aiplatform.googleapis.com) is deliberately absent and
  # must never be added: the app project never calls Vertex AI (spec §1.3, §6.4).
  services = toset([
    "artifactregistry.googleapis.com",
    "cloudbuild.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "firebase.googleapis.com",
    "firebaserules.googleapis.com",
    "firestore.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "identitytoolkit.googleapis.com",
    "run.googleapis.com",
    "secretmanager.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
  ])
}

resource "google_project_service" "this" {
  for_each = local.services

  service = each.key

  # Never disable an API, not even on destroy (spec §1.3). ABANDON also means
  # removing a service from this list only drops it from the state.
  deletion_policy            = "ABANDON"
  disable_on_destroy         = false
  disable_dependent_services = false

  lifecycle {
    precondition {
      condition     = !contains(local.services, "aiplatform.googleapis.com")
      error_message = "Vertex AI must not be enabled in the app project (spec §1.3)."
    }
  }
}
