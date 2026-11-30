output "project_number" {
  value = var.project_number
}

output "workload_identity_pool" {
  description = "Pool resource name, used in the deployer bindings."
  value       = google_iam_workload_identity_pool.github.name
}

output "workload_identity_provider" {
  description = "Provider resource name, used by google-github-actions/auth."
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "firebase_web_config" {
  description = "Public Firebase web config (FIREBASE_WEB_CONFIG). Not secret."
  value = jsonencode({
    apiKey            = data.google_firebase_web_app_config.this.api_key
    authDomain        = data.google_firebase_web_app_config.this.auth_domain
    projectId         = var.project_id
    storageBucket     = data.google_firebase_web_app_config.this.storage_bucket
    messagingSenderId = data.google_firebase_web_app_config.this.messaging_sender_id
    appId             = google_firebase_web_app.this.app_id
  })
}

output "firebase_sessions_role" {
  description = "Custom role for the runtime service accounts."
  value       = google_project_iam_custom_role.firebase_sessions.name
}
