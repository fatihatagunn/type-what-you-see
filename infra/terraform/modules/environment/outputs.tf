output "service" {
  value = google_cloud_run_v2_service.this.name
}

output "service_urls" {
  value = google_cloud_run_v2_service.this.urls
}

output "deployer" {
  value = google_service_account.deployer.email
}

output "database" {
  value = google_firestore_database.this.name
}
