# ==============================================================================
# Módulo: kvm-libvirt/network
# Centraliza la configuración de bridges Linux (DMZ / LAN) en el host KVM.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"
}

variable "bridge_dmz" {
  description = "Nombre del bridge Linux del host KVM conectado a la red DMZ."
  type        = string
  default     = "br-dmz"
}

variable "bridge_lan" {
  description = "Nombre del bridge Linux del host KVM conectado a la red LAN privada."
  type        = string
  default     = "br-lan"
}

output "bridge_dmz" {
  description = "Bridge DMZ para interfaces primarias."
  value       = var.bridge_dmz
}

output "bridge_lan" {
  description = "Bridge LAN para interfaces secundarias (Multus)."
  value       = var.bridge_lan
}
