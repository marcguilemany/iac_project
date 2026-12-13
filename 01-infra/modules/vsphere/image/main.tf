# ==============================================================================
# Módulo: vsphere/image
# Centraliza la referencia a ISO desatendida (datastore + ruta) y guest_id.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    vsphere = {
      source  = "hashicorp/vsphere"
      version = "~> 2.10"
    }
  }
}

variable "datacenter_id" {
  description = "ID del Datacenter en vCenter."
  type        = string
}

variable "guest_id" {
  description = "Identificador de SO guest en VMware (ej. sles15_64Guest)."
  type        = string
  default     = "sles15_64Guest"
}

variable "iso_datastore" {
  description = "Nombre del Datastore que aloja la ISO (vacío si se usa PXE/SUSE Manager)."
  type        = string
  default     = ""
}

variable "iso_path" {
  description = "Ruta relativa de la ISO dentro del datastore."
  type        = string
  default     = ""
}

data "vsphere_datastore" "iso_datastore" {
  count         = var.iso_datastore != "" ? 1 : 0
  name          = var.iso_datastore
  datacenter_id = var.datacenter_id
}

output "guest_id" {
  description = "ID de SO guest configurado."
  value       = var.guest_id
}

output "iso_datastore_id" {
  description = "ID del datastore de ISOs (o vacío si no se usa ISO)."
  value       = var.iso_datastore != "" ? data.vsphere_datastore.iso_datastore[0].id : ""
}

output "iso_path" {
  description = "Ruta relativa de la ISO."
  value       = var.iso_path
}
