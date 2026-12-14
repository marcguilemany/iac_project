# ==============================================================================
# Módulo: gcp/storage
# Normaliza la política de discos de arranque SSD para las instancias GCP.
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

variable "boot_disk_type" {
  description = "Tipo de disco persistente en GCP (pd-ssd, pd-balanced o pd-standard)."
  type        = string
  default     = "pd-ssd"
}

variable "vms" {
  description = "Mapa de VMs con su tamaño de disco en GB."
  type = map(object({
    disk_gb = number
  }))
}

output "disk_config" {
  description = "Configuración de disco boot por VM."
  value = {
    for name, vm in var.vms : name => {
      size_gb = vm.disk_gb
      type    = var.boot_disk_type
    }
  }
}
