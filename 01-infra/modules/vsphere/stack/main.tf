# ==============================================================================
# Módulo Stack: vsphere/stack
# Orquestador único que ensambla internamente los módulos atómicos:
#   ../network + ../image + ../storage -> ../compute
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

variable "datacenter" {
  type = string
}

variable "compute_cluster" {
  type = string
}

variable "datastore" {
  type = string
}

variable "thin_provisioned" {
  type    = bool
  default = true
}

variable "vm_folder" {
  type = string
}

variable "manage_dvs_portgroups" {
  type    = bool
  default = false
}

variable "dvs_name" {
  type    = string
  default = "DSwitch-Prod"
}

variable "portgroup_dmz_name" {
  type    = string
  default = "VLAN_1009_DMZ"
}

variable "portgroup_dmz_vlan_id" {
  type    = number
  default = 1009
}

variable "portgroup_lan_name" {
  type    = string
  default = "VLAN_1008_LAN"
}

variable "portgroup_lan_vlan_id" {
  type    = number
  default = 1008
}

variable "guest_id" {
  type    = string
  default = "sles15_64Guest"
}

variable "iso_datastore" {
  type    = string
  default = ""
}

variable "iso_path" {
  type    = string
  default = ""
}

variable "ssh_user" {
  type    = string
  default = "devops"
}

variable "vms" {
  description = "Mapa de VMs a aprovisionar en VMware vSphere."
  type = map(object({
    cpus           = number
    ram_mb         = number
    disk_gb        = number
    ip_mgmt        = string
    ip_dmz         = string
    ip_lan         = optional(string, "")
    enable_lan_nic = optional(bool, false)
    group          = optional(string, "nodes")
    roles          = optional(list(string), [])
  }))
}

data "vsphere_datacenter" "dc" {
  name = var.datacenter
}

module "network" {
  source = "../network"

  datacenter_id         = data.vsphere_datacenter.dc.id
  manage_dvs_portgroups = var.manage_dvs_portgroups
  dvs_name              = var.dvs_name
  portgroup_dmz_name    = var.portgroup_dmz_name
  portgroup_dmz_vlan_id = var.portgroup_dmz_vlan_id
  portgroup_lan_name    = var.portgroup_lan_name
  portgroup_lan_vlan_id = var.portgroup_lan_vlan_id
}

module "image" {
  source = "../image"

  datacenter_id = data.vsphere_datacenter.dc.id
  guest_id      = var.guest_id
  iso_datastore = var.iso_datastore
  iso_path      = var.iso_path
}

module "storage" {
  source = "../storage"

  datacenter_id    = data.vsphere_datacenter.dc.id
  datastore        = var.datastore
  thin_provisioned = var.thin_provisioned
}

module "compute" {
  source = "../compute"

  datacenter_id    = data.vsphere_datacenter.dc.id
  compute_cluster  = var.compute_cluster
  vm_folder        = var.vm_folder
  dmz_network_id   = module.network.dmz_network_id
  lan_network_id   = module.network.lan_network_id
  datastore_id     = module.storage.datastore_id
  thin_provisioned = module.storage.thin_provisioned
  guest_id         = module.image.guest_id
  iso_datastore_id = module.image.iso_datastore_id
  iso_path         = module.image.iso_path
  ssh_user         = var.ssh_user
  vms              = var.vms
}

output "vms" {
  value = module.compute.vms
}
