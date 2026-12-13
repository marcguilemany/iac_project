# ==============================================================================
# Módulo: kvm-libvirt/image
# Gestiona la ISO de arranque desatendido o, alternativamente, un volumen base
# qcow2 (cloud-image) en el pool de libvirt.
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
  description = "Pool de almacenamiento en libvirt donde alojar la imagen base (si se usa base_image_source)."
  type        = string
  default     = "default"
}

variable "iso_path" {
  description = "Ruta en el host KVM a la ISO AutoYaST (vacío si se arranca por PXE o imagen base)."
  type        = string
  default     = ""
}

variable "base_image_name" {
  description = "Nombre del volumen base qcow2 en el pool (solo si base_image_source no está vacío)."
  type        = string
  default     = ""
}

variable "base_image_source" {
  description = "Ruta local o URL de una imagen base qcow2 para clonar discos (opcional)."
  type        = string
  default     = ""
}

resource "libvirt_volume" "base_image" {
  count  = var.base_image_source != "" ? 1 : 0
  name   = var.base_image_name != "" ? var.base_image_name : "base-os-image.qcow2"
  pool   = var.storage_pool
  source = var.base_image_source
  format = "qcow2"
}

output "iso_path" {
  description = "Ruta a la ISO de arranque desatendido."
  value       = var.iso_path
}

output "base_volume_id" {
  description = "ID del volumen base qcow2 en libvirt (o null si se crean discos vacíos)."
  value       = var.base_image_source != "" ? libvirt_volume.base_image[0].id : null
}
