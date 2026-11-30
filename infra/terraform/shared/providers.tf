# Credentials come from GOOGLE_OAUTH_ACCESS_TOKEN, a short-lived token that
# scripts/gcp/terraform.sh passes into the container (spec §10.3). No key files.
#
# User credentials need a quota project for some APIs (Firebase among them), so
# requests are billed to the app project itself.
provider "google" {
  project               = var.project_id
  region                = var.region
  user_project_override = true
  billing_project       = var.project_id
}

provider "google-beta" {
  project               = var.project_id
  region                = var.region
  user_project_override = true
  billing_project       = var.project_id
}
