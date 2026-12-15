variable "project_id" {
  description = "Your GCP project ID"
  type        = string
}

variable "region" {
  description = "Your region"
  type        = string
  default     = "europe-west3"
}

variable "dataset_id" {
  description = "The BigQuery dataset from session 2"
  type        = string
  default     = "freight"
}

variable "shipper_id" {
  description = "Your launch customer"
  type        = string
  default     = "SHP05"
}

variable "alert_email" {
  description = "Where alerts go"
  type        = string
}

variable "alert_after_minutes" {
  description = "Alert when a message has waited this long. Below the 2-minute freshness target."
  type        = number
  default     = 1
}

variable "operator_email" {
  description = "Your Google account. It is allowed to run the scheduled query as its service account."
  type        = string
}

variable "webhook_image" {
  description = "The webhook's container image in Artifact Registry"
  type        = string
}

variable "backup_retention_days" {
  description = "How many days the nightly backup files are kept in the EU bucket"
  type        = number
  default     = 90
}

variable "traffic_alert_enabled" {
  description = "Email when no events arrive for 15 minutes. Turn off when the generators are not running."
  type        = bool
  default     = true
}