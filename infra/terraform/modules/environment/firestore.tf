resource "google_firestore_database" "this" {
  name        = local.database
  location_id = var.region
  type        = "FIRESTORE_NATIVE"

  delete_protection_state = local.prod ? "DELETE_PROTECTION_ENABLED" : "DELETE_PROTECTION_DISABLED"
  # Production data is never deleted by Terraform (spec §1.3).
  deletion_policy = local.prod ? "ABANDON" : "DELETE"
}
