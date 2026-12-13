terraform {
  required_version = ">= 1.6.0"

  required_providers {
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
  }
}

variable "vboxmanage_bin" {
  description = "Ruta al ejecutable/symlink VBoxManage en WSL2."
  type        = string
  default     = "/usr/local/bin/VBoxManage"
}

variable "expected_vboxmanage_target" {
  description = "Ruta esperada del binario VBoxManage.exe en Windows."
  type        = string
  default     = "/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"
}

variable "hostonly_dmz_adapter" {
  description = "Adaptador Host-Only para DMZ (vacío = autodetectar)."
  type        = string
  default     = ""
}

variable "hostonly_lan_adapter" {
  description = "Adaptador Host-Only para LAN privada (vacío = autodetectar)."
  type        = string
  default     = ""
}

data "external" "vbox_network" {
  program = ["bash", "${path.module}/scripts/detect-vbox-network.sh"]

  query = {
    vboxmanage_bin  = var.vboxmanage_bin
    expected_target = var.expected_vboxmanage_target
    override_dmz    = var.hostonly_dmz_adapter
    override_lan    = var.hostonly_lan_adapter
  }
}

output "vbox_bin" {
  description = "Ruta verificada a VBoxManage."
  value       = data.external.vbox_network.result.vbox_bin
}

output "dmz_adapter" {
  description = "Nombre del adaptador Host-Only para la red DMZ."
  value       = data.external.vbox_network.result.dmz_adapter
}

output "lan_adapter" {
  description = "Nombre del adaptador Host-Only para la red LAN privada."
  value       = data.external.vbox_network.result.lan_adapter
}

output "default_machine_folder" {
  description = "Carpeta por defecto de máquinas VirtualBox."
  value       = data.external.vbox_network.result.default_machine_folder
}

output "symlink_valid" {
  description = "Indica si /usr/local/bin/VBoxManage apunta exactamente a VBoxManage.exe."
  value       = data.external.vbox_network.result.symlink_valid == "true"
}
