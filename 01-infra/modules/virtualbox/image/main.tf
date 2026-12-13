# ==============================================================================
# Módulo: virtualbox/image
# Centraliza la referencia a la imagen/ISO de sistema operativo y tipo de guest.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"
}

variable "os_type" {
  description = "Tipo de sistema operativo VirtualBox (ej. OpenSUSE_64, Ubuntu_64)."
  type        = string
  default     = "OpenSUSE_64"
}

variable "iso_path" {
  description = "Ruta a la ISO de instalación desatendida (formato Windows en WSL2, ej. C:\\ISOs\\sles16-autoyast.iso)."
  type        = string
  default     = ""
}

output "os_type" {
  description = "Tipo de sistema operativo configurado para las VMs."
  value       = var.os_type
}

output "iso_path" {
  description = "Ruta a la ISO de instalación desatendida."
  value       = var.iso_path
}
