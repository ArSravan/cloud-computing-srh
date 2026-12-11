terraform {
  required_version = ">= 1.5"

  backend "gcs" {
    bucket = "cloud-computing-515018-tfstate"
    prefix = "platform"
  }

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}