# ==============================================================================
# Módulo: vsphere/storage
# Resuelve el Datastore y política de aprovisionamiento de discos VMDK.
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

variable "datastore" {
  description = "Nombre del Datastore para los discos VMDK."
  type        = string
}

variable "thin_provisioned" {
  description = "Usar aprovisionamiento thin para los discos VMDK."
  type        = bool
  default     = true
}

data "vsphere_datastore" "datastore" {
  name          = var.datastore
  datacenter_id = var.datacenter_id
}

output "datastore_id" {
  description = "ID del Datastore resuelto en vCenter."
  value       = data.vsphere_datastore.datastore.id
}

output "thin_provisioned" {
  description = "Política de aprovisionamiento thin para discos."
  value       = var.thin_provisioned
}
