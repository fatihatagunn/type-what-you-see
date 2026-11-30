# Keeps the 3 most recent images and every image tagged serving or previous, so
# the image of a running or rollback revision is never deleted (spec §10.3).
resource "google_artifact_registry_repository" "this" {
  location      = var.region
  repository_id = local.repository
  format        = "DOCKER"
  description   = "App images (${var.environment})"

  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "keep-serving-and-previous"
    action = "KEEP"
    condition {
      tag_state    = "TAGGED"
      tag_prefixes = ["serving", "previous"]
    }
  }

  cleanup_policies {
    id     = "keep-3-most-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 3
    }
  }

  cleanup_policies {
    id     = "delete-the-rest"
    action = "DELETE"
    condition {
      tag_state = "ANY"
    }
  }
}
