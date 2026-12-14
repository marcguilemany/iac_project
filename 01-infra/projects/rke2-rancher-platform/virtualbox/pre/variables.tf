# ==============================================================================
# Variables del proyecto rke2-rancher-platform (VirtualBox - Entorno PRE - VirtualBox)
# ==============================================================================

variable "vboxmanage_bin" {
  type    = string
  default = "/usr/local/bin/VBoxManage"
}

variable "vm_base_folder" {
  type    = string
  default = ""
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
  description = "Máquinas del entorno PRE (1 nodo gestión Rancher + 3 nodos RKE2 HA)."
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

  default = {
    "rancher-mgmt-pre-01" = {
      cpus             = 2
      ram_mb           = 6144
      disk_gb          = 60
      ip_mgmt          = "192.168.66.10"
      ip_dmz           = "192.168.66.10"
      mac_dmz          = "08:00:27:21:00:10"
      enable_lan_nic   = false
      promiscuous_mode = false
      group            = "rancher_mgmt"
      roles            = ["management"]
    }
    "rke2-node-pre-01" = {
      cpus             = 2
      ram_mb           = 6144
      disk_gb          = 60
      ip_mgmt          = "192.168.66.11"
      ip_dmz           = "192.168.66.11"
      ip_lan           = "192.168.67.11"
      mac_dmz          = "08:00:27:21:00:11"
      mac_lan          = "08:00:27:21:00:11"
      enable_lan_nic   = true
      promiscuous_mode = true
      group            = "rke2_cluster"
      roles            = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-pre-02" = {
      cpus             = 2
      ram_mb           = 6144
      disk_gb          = 60
      ip_mgmt          = "192.168.66.12"
      ip_dmz           = "192.168.66.12"
      ip_lan           = "192.168.67.12"
      mac_dmz          = "08:00:27:21:00:12"
      mac_lan          = "08:00:27:21:00:12"
      enable_lan_nic   = true
      promiscuous_mode = true
      group            = "rke2_cluster"
      roles            = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-pre-03" = {
      cpus             = 2
      ram_mb           = 6144
      disk_gb          = 60
      ip_mgmt          = "192.168.66.13"
      ip_dmz           = "192.168.66.13"
      ip_lan           = "192.168.67.13"
      mac_dmz          = "08:00:27:21:00:13"
      mac_lan          = "08:00:27:21:00:13"
      enable_lan_nic   = true
      promiscuous_mode = true
      group            = "rke2_cluster"
      roles            = ["etcd", "controlplane", "worker"]
    }
  }
}
