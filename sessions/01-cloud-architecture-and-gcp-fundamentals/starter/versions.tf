terraform {
  required_version = ">= 1.5"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }

  # Stretch: store your state in a bucket instead of on disk.
  backend "gcs" {
    bucket = "cloud-computing-515018-tfstate"
    prefix = "session-01"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}
