# ==============================================================================
# Módulo: gcp/image
# Resuelve la imagen oficial de SUSE (SLES 15 SP7 u openSUSE Leap) en GCP.
# En cloud pública se omite la Fase 2 (AutoYaST) al arrancar desde imagen oficial.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

variable "image_project" {
  description = "Proyecto GCP de la imagen (ej. suse-cloud o opensuse-cloud)."
  type        = string
  default     = "suse-cloud"
}

variable "image_family" {
  description = "Familia de imagen (ej. sles-15-sp7 o opensuse-leap)."
  type        = string
  default     = "sles-15-sp7"
}

data "google_compute_image" "os" {
  project = var.image_project
  family  = var.image_family
}

output "image_self_link" {
  description = "Self-link de la imagen seleccionada en GCP."
  value       = data.google_compute_image.os.self_link
}
