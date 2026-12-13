# ==============================================================================
# Módulo: vsphere/network
# Resuelve o crea los Distributed PortGroups DMZ/LAN con políticas de seguridad
# habilitadas (forged_transmits y allow_mac_changes) para Multus CNI y MetalLB.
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

variable "manage_dvs_portgroups" {
  description = "Si es true, crea los Distributed PortGroups en el DVS; si es false, usa los existentes."
  type        = bool
  default     = false
}

variable "dvs_name" {
  description = "Nombre del Distributed Virtual Switch (solo si manage_dvs_portgroups = true)."
  type        = string
  default     = "DSwitch-Prod"
}

variable "portgroup_dmz_name" {
  description = "Nombre del PortGroup para red DMZ."
  type        = string
  default     = "VLAN_1009_DMZ"
}

variable "portgroup_dmz_vlan_id" {
  description = "VLAN ID para DMZ."
  type        = number
  default     = 1009
}

variable "portgroup_lan_name" {
  description = "Nombre del PortGroup para red LAN privada."
  type        = string
  default     = "VLAN_1008_LAN"
}

variable "portgroup_lan_vlan_id" {
  description = "VLAN ID para LAN privada."
  type        = number
  default     = 1008
}

data "vsphere_distributed_virtual_switch" "dvs" {
  count         = var.manage_dvs_portgroups ? 1 : 0
  name          = var.dvs_name
  datacenter_id = var.datacenter_id
}

resource "vsphere_distributed_port_group" "dmz" {
  count                           = var.manage_dvs_portgroups ? 1 : 0
  name                            = var.portgroup_dmz_name
  distributed_virtual_switch_uuid = data.vsphere_distributed_virtual_switch.dvs[0].id
  vlan_id                         = var.portgroup_dmz_vlan_id
  allow_forged_transmits          = true
  allow_mac_changes               = true
}

resource "vsphere_distributed_port_group" "lan" {
  count                           = var.manage_dvs_portgroups ? 1 : 0
  name                            = var.portgroup_lan_name
  distributed_virtual_switch_uuid = data.vsphere_distributed_virtual_switch.dvs[0].id
  vlan_id                         = var.portgroup_lan_vlan_id
  allow_forged_transmits          = true
  allow_mac_changes               = true
}

data "vsphere_network" "dmz_existing" {
  count         = var.manage_dvs_portgroups ? 0 : 1
  name          = var.portgroup_dmz_name
  datacenter_id = var.datacenter_id
}

data "vsphere_network" "lan_existing" {
  count         = var.manage_dvs_portgroups ? 0 : 1
  name          = var.portgroup_lan_name
  datacenter_id = var.datacenter_id
}

output "dmz_network_id" {
  description = "ID de red vSphere para DMZ."
  value       = var.manage_dvs_portgroups ? vsphere_distributed_port_group.dmz[0].id : data.vsphere_network.dmz_existing[0].id
}

output "lan_network_id" {
  description = "ID de red vSphere para LAN privada."
  value       = var.manage_dvs_portgroups ? vsphere_distributed_port_group.lan[0].id : data.vsphere_network.lan_existing[0].id
}
