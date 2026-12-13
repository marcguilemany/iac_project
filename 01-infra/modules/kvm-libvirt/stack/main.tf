# ==============================================================================
# Módulo Stack: kvm-libvirt/stack
# Orquestador único que ensambla internamente los módulos atómicos:
#   ../network + ../image + ../storage -> ../compute
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"
}

variable "storage_pool" {
  type    = string
  default = "default"
}

variable "bridge_dmz" {
  type    = string
  default = "br-dmz"
}

variable "bridge_lan" {
  type    = string
  default = "br-lan"
}

variable "iso_path" {
  type    = string
  default = ""
}

variable "base_image_name" {
  type    = string
  default = ""
}

variable "base_image_source" {
  type    = string
  default = ""
}

variable "ssh_user" {
  type    = string
  default = "devops"
}

variable "vms" {
  description = "Mapa de VMs a aprovisionar en KVM/libvirt."
  type = map(object({
    cpus                   = number
    ram_mb                 = number
    disk_gb                = number
    ip_mgmt                = string
    ip_dmz                 = string
    ip_lan                 = optional(string, "")
    mac_dmz                = string
    mac_lan                = optional(string, "")
    enable_lan_nic         = optional(bool, false)
    trust_guest_rx_filters = optional(bool, false)
    group                  = optional(string, "nodes")
    roles                  = optional(list(string), [])
  }))
}

module "network" {
  source = "../network"

  bridge_dmz = var.bridge_dmz
  bridge_lan = var.bridge_lan
}

module "image" {
  source = "../image"

  storage_pool      = var.storage_pool
  iso_path          = var.iso_path
  base_image_name   = var.base_image_name
  base_image_source = var.base_image_source
}

module "storage" {
  source = "../storage"

  storage_pool   = var.storage_pool
  base_volume_id = module.image.base_volume_id
  disks = {
    for name, vm in var.vms : name => { size_gb = vm.disk_gb }
  }
}

module "compute" {
  source = "../compute"

  bridge_dmz = module.network.bridge_dmz
  bridge_lan = module.network.bridge_lan
  iso_path   = module.image.iso_path
  volume_ids = module.storage.volume_ids
  ssh_user   = var.ssh_user
  vms        = var.vms
}

output "vms" {
  value = module.compute.vms
}
