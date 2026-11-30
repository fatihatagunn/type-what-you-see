data "terraform_remote_state" "shared" {
  backend = "gcs"
  config = {
    bucket = "type-what-you-see-tfstate"
    prefix = "shared"
  }
}

module "environment" {
  source = "../modules/environment"

  project_id     = var.project_id
  project_number = var.project_number
  region         = var.region
  environment    = "production"
  max_instances  = 5

  # Only workflows running on main can deploy production; no pull request workflow can get these credentials (spec §10.5).
  deployer_account_id = "prod-deployer"
  deployer_principal  = "principalSet://iam.googleapis.com/${data.terraform_remote_state.shared.outputs.workload_identity_pool}/attribute.repo_ref/${var.github_repository_id}@refs/heads/main"

  firebase_web_config    = data.terraform_remote_state.shared.outputs.firebase_web_config
  firebase_sessions_role = data.terraform_remote_state.shared.outputs.firebase_sessions_role
  environment_label      = var.environment_label
  mounted_secrets        = var.mounted_secrets
}

output "service" {
  value = module.environment.service
}

output "service_urls" {
  value = module.environment.service_urls
}

output "deployer" {
  value = module.environment.deployer
}
