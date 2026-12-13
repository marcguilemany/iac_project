# ==============================================================================
# Módulo Stack: virtualbox/stack
# Orquestador único que ensambla internamente los módulos atómicos:
#   ../network + ../image + ../storage -> ../compute
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"
}

variable "vboxmanage_bin" {
  type    = string
  default = "/usr/local/bin/VBoxManage"
}

variable "expected_vboxmanage_target" {
  type    = string
  default = "/mnt/c/Program Files/Oracle/VirtualBox/VBoxManage.exe"
}

variable "vm_base_folder" {
  type    = string
  default = ""
}

variable "os_type" {
  type    = string
  default = "OpenSUSE_64"
}

variable "iso_path" {
  type    = string
  default = ""
}

variable "hostonly_dmz_adapter" {
  type    = string
  default = ""
}

variable "hostonly_lan_adapter" {
  type    = string
  default = ""
}

variable "start_vms" {
  type    = bool
  default = false
}

variable "ssh_user" {
  type    = string
  default = "devops"
}

variable "vms" {
  description = "Mapa de VMs a aprovisionar en VirtualBox."
  type = map(object({
    cpus             = number
    ram_mb           = number
    disk_gb          = number
    ip_mgmt          = string
    ip_dmz           = string
    ip_lan           = optional(string, "")
    mac_dmz          = string
    mac_lan          = optional(string, "")
    enable_lan_nic   = optional(bool, false)
    promiscuous_mode = optional(bool, false)
    group            = optional(string, "nodes")
    roles            = optional(list(string), [])
  }))
}

module "network" {
  source = "../network"

  vboxmanage_bin             = var.vboxmanage_bin
  expected_vboxmanage_target = var.expected_vboxmanage_target
  hostonly_dmz_adapter       = var.hostonly_dmz_adapter
  hostonly_lan_adapter       = var.hostonly_lan_adapter
}

module "image" {
  source = "../image"

  os_type  = var.os_type
  iso_path = var.iso_path
}

module "storage" {
  source = "../storage"

  vbox_bin    = module.network.vbox_bin
  base_folder = var.vm_base_folder != "" ? var.vm_base_folder : module.network.default_machine_folder
  disks = {
    for name, vm in var.vms : name => { size_gb = vm.disk_gb }
  }
}

module "compute" {
  source = "../compute"

  vbox_bin    = module.network.vbox_bin
  dmz_adapter = module.network.dmz_adapter
  lan_adapter = module.network.lan_adapter
  base_folder = var.vm_base_folder
  os_type     = module.image.os_type
  iso_path    = module.image.iso_path
  disk_paths  = module.storage.disk_paths
  start_vms   = var.start_vms
  ssh_user    = var.ssh_user
  vms         = var.vms
}

output "vbox_environment" {
  value = {
    vbox_bin      = module.network.vbox_bin
    dmz_adapter   = module.network.dmz_adapter
    lan_adapter   = module.network.lan_adapter
    symlink_valid = module.network.symlink_valid
  }
}

output "vms" {
  value = module.compute.vms
}
