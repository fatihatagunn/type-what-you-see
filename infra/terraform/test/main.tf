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
  environment    = "test"
  max_instances  = 2

  # Any workflow of this repository can deploy test (spec §10.5, §10.9).
  deployer_account_id = "test-deployer"
  deployer_principal  = "principalSet://iam.googleapis.com/${data.terraform_remote_state.shared.outputs.workload_identity_pool}/attribute.repository_id/${var.github_repository_id}"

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
