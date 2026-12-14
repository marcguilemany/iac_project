# ==============================================================================
# Proyecto: rke2-rancher-platform | Proveedor: GCP | Entorno: TEST (Google Cloud Platform)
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

provider "google" {
  project = var.gcp_project_id
  region  = var.gcp_region
  zone    = var.gcp_zone
}

module "stack" {
  source = "../../../../modules/gcp/stack"

  name_prefix         = var.name_prefix
  region              = var.gcp_region
  zone                = var.gcp_zone
  dmz_subnet_cidr     = var.dmz_subnet_cidr
  lan_subnet_cidr     = var.lan_subnet_cidr
  admin_source_ranges = var.admin_source_ranges
  image_project       = var.image_project
  image_family        = var.image_family
  boot_disk_type      = var.boot_disk_type
  ssh_user            = var.ssh_user
  ssh_public_key      = var.ssh_public_key
  ssh_public_key_path = var.ssh_public_key_path
  vms                 = var.vms
}
