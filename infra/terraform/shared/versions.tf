terraform {
  required_version = "= 1.17.2"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "= 8.12.0"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "= 8.12.0"
    }
  }

  # Bucket created during bootstrap (spec §10.2). Each root has its own prefix,
  # so applying one root can never change another root's state.
  backend "gcs" {
    bucket = "type-what-you-see-tfstate"
    prefix = "shared"
  }
}
