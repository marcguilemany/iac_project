# ==============================================================================
# Módulo: virtualbox/storage
# Crea y gestiona los discos .vdi vacíos de forma independiente al cómputo.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

variable "vbox_bin" {
  description = "Ruta al ejecutable VBoxManage (procedente del módulo network)."
  type        = string
}

variable "base_folder" {
  description = "Carpeta base donde crear los ficheros .vdi."
  type        = string
}

variable "disks" {
  description = "Mapa de discos a crear (clave = nombre lógico del disco, ej. nombre de la VM)."
  type = map(object({
    size_gb = number
  }))
}

locals {
  disk_paths = {
    for name, cfg in var.disks : name => "${var.base_folder}/${name}/${name}.vdi"
  }
}

resource "null_resource" "vdi_disk" {
  for_each = var.disks

  triggers = {
    vbox_bin  = var.vbox_bin
    disk_path = local.disk_paths[each.key]
    size_mb   = tostring(each.value.size_gb * 1024)
  }

  provisioner "local-exec" {
    interpreter = ["bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      VBOX="${self.triggers.vbox_bin}"
      DISK="${self.triggers.disk_path}"
      if "$VBOX" showmediuminfo disk "$DISK" >/dev/null 2>&1; then
        echo "[INFO] El disco $DISK ya existe; se reutiliza."
      else
        "$VBOX" createmedium disk --filename "$DISK" --size "${self.triggers.size_mb}" --format VDI
      fi
    EOT
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      VBOX="${self.triggers.vbox_bin}"
      DISK="${self.triggers.disk_path}"
      "$VBOX" closemedium disk "$DISK" --delete 2>/dev/null || true
    EOT
  }
}

output "disk_paths" {
  description = "Mapa de rutas de discos .vdi creados por nombre lógico."
  value       = local.disk_paths
  depends_on  = [null_resource.vdi_disk]
}
