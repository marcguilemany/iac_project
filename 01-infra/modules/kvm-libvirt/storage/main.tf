# ==============================================================================
# Módulo: kvm-libvirt/storage
# Crea los volúmenes qcow2 de cada VM de forma desacoplada del cómputo.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.8"
    }
  }
}

variable "storage_pool" {
  description = "Nombre del pool de almacenamiento en libvirt."
  type        = string
  default     = "default"
}

variable "base_volume_id" {
  description = "ID opcional de volumen base qcow2 (output de kvm-libvirt/image)."
  type        = string
  default     = null
}

variable "disks" {
  description = "Mapa de discos a crear (clave = nombre lógico del disco / VM)."
  type = map(object({
    size_gb = number
  }))
}

resource "libvirt_volume" "vm_disk" {
  for_each = var.disks

  name           = "${each.key}.qcow2"
  pool           = var.storage_pool
  format         = "qcow2"
  size           = each.value.size_gb * 1024 * 1024 * 1024
  base_volume_id = var.base_volume_id
}

output "volume_ids" {
  description = "Mapa de IDs de volúmenes libvirt creados por nombre lógico."
  value = {
    for name, vol in libvirt_volume.vm_disk : name => vol.id
  }
}
