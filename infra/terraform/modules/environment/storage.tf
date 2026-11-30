# Stored files: private, reached only through the files route (spec §7.7).
resource "google_storage_bucket" "files" {
  name                        = local.files_bucket
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false
}

# Cloud Build sources and logs (spec §10.6).
resource "google_storage_bucket" "builds" {
  name                        = local.build_bucket
  location                    = var.region
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = !local.prod

  lifecycle_rule {
    condition {
      age            = 7
      matches_prefix = ["source/"]
    }
    action {
      type = "Delete"
    }
  }

  lifecycle_rule {
    condition {
      age            = 30
      matches_prefix = ["logs/"]
    }
    action {
      type = "Delete"
    }
  }
}
