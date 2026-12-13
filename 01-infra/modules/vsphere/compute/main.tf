# ==============================================================================
# Módulo: vsphere/compute
# Crea las VMs en vCenter consumiendo los outputs de `network`, `image` y `storage`.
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

variable "compute_cluster" {
  description = "Nombre del Cluster de cómputo en vCenter."
  type        = string
}

variable "vm_folder" {
  description = "Carpeta destino de las VMs en vCenter."
  type        = string
}

variable "dmz_network_id" {
  description = "ID de red DMZ (output de vsphere/network)."
  type        = string
}

variable "lan_network_id" {
  description = "ID de red LAN (output de vsphere/network)."
  type        = string
}

variable "datastore_id" {
  description = "ID del Datastore (output de vsphere/storage)."
  type        = string
}

variable "thin_provisioned" {
  description = "Política thin_provisioned (output de vsphere/storage)."
  type        = bool
  default     = true
}

variable "guest_id" {
  description = "ID de SO guest (output de vsphere/image)."
  type        = string
}

variable "iso_datastore_id" {
  description = "ID del Datastore de ISOs (output de vsphere/image)."
  type        = string
  default     = ""
}

variable "iso_path" {
  description = "Ruta de la ISO (output de vsphere/image)."
  type        = string
  default     = ""
}

variable "ssh_user" {
  description = "Usuario SSH por defecto."
  type        = string
  default     = "devops"
}

variable "vms" {
  description = "Mapa de máquinas virtuales a desplegar."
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

data "vsphere_compute_cluster" "cluster" {
  name          = var.compute_cluster
  datacenter_id = var.datacenter_id
}

resource "vsphere_virtual_machine" "vm" {
  for_each = var.vms

  name             = each.key
  resource_pool_id = data.vsphere_compute_cluster.cluster.resource_pool_id
  datastore_id     = var.datastore_id
  folder           = var.vm_folder

  num_cpus = each.value.cpus
  memory   = each.value.ram_mb
  guest_id = var.guest_id

  wait_for_guest_net_timeout = 0
  wait_for_guest_ip_timeout  = 0

  network_interface {
    network_id   = var.dmz_network_id
    adapter_type = "vmxnet3"
  }

  dynamic "network_interface" {
    for_each = each.value.enable_lan_nic ? [1] : []
    content {
      network_id   = var.lan_network_id
      adapter_type = "vmxnet3"
    }
  }

  disk {
    label            = "disk0"
    size             = each.value.disk_gb
    thin_provisioned = var.thin_provisioned
  }

  dynamic "cdrom" {
    for_each = var.iso_datastore_id != "" && var.iso_path != "" ? [1] : []
    content {
      datastore_id = var.iso_datastore_id
      path         = var.iso_path
    }
  }
}

output "vms" {
  description = "Mapa de VMs aprovisionadas con las MACs asignadas por vCenter."
  value = {
    for name, vm in var.vms : name => {
      name     = vsphere_virtual_machine.vm[name].name
      ip_mgmt  = vm.ip_mgmt
      ip_dmz   = vm.ip_dmz
      ip_lan   = vm.ip_lan
      mac_dmz  = vsphere_virtual_machine.vm[name].network_interface[0].mac_address
      mac_lan  = vm.enable_lan_nic ? vsphere_virtual_machine.vm[name].network_interface[1].mac_address : ""
      group    = vm.group
      roles    = vm.roles
      ssh_user = var.ssh_user
    }
  }
}
