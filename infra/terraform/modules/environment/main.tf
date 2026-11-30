locals {
  app    = "type-what-you-see"
  suffix = var.environment == "production" ? "" : "-test"
  prod   = var.environment == "production"

  # Keep in sync with scripts/gcp/common.sh (spec §10.9.2).
  service          = "${local.app}${local.suffix}"
  repository       = "${local.app}${local.suffix}"
  runtime_account  = "${local.app}${local.suffix}-run"
  build_account    = "${local.app}${local.suffix}-build"
  database         = local.prod ? "(default)" : "test"
  files_bucket     = "${var.project_id}-files${local.suffix}"
  build_bucket     = "${var.project_id}-builds${local.suffix}"
  secret_ids       = { for s in ["cookie-keys", "unsplash-access-key", "pexels-api-key"] : s => "${s}${local.suffix}" }
  secret_env_names = { "cookie-keys" = "COOKIE_KEYS", "unsplash-access-key" = "UNSPLASH_ACCESS_KEY", "pexels-api-key" = "PEXELS_API_KEY" }

  # Limits a Firestore role to this environment's database (spec §10.5).
  database_condition = "resource.name == 'projects/${var.project_id}/databases/${local.database}' || resource.name.startsWith('projects/${var.project_id}/databases/${local.database}/')"

  env = merge(
    local.default_settings,
    var.app_settings,
    {
      ENVIRONMENT         = var.environment
      ENVIRONMENT_LABEL   = local.prod ? "" : var.environment_label
      GCP_PROJECT_ID      = var.project_id
      FILES_BUCKET        = local.files_bucket
      FIREBASE_WEB_CONFIG = var.firebase_web_config
    },
    # Only the test service sets the database (spec §10.9.2).
    local.prod ? {} : { FIRESTORE_DATABASE_ID = local.database },
  )
}
