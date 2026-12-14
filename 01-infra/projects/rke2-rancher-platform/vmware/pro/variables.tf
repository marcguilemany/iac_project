# ==============================================================================
# Variables del proyecto rke2-rancher-platform (VMware vSphere - Entorno PRO - VMware vSphere)
# ==============================================================================

variable "vsphere_server" {
  type = string
}

variable "vsphere_user" {
  type = string
}

variable "vsphere_password" {
  type      = string
  sensitive = true
}

variable "vsphere_allow_unverified_ssl" {
  type    = bool
  default = false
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

variable "vm_folder" {
  type    = string
  default = "rke2-rancher-platform-pro"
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
  description = "Máquinas del entorno PRO (valores por defecto USA CPD W: DMZ 100.75.9.128/25, LAN 100.75.9.0/25)."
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

  default = {
    "rancher-mgmt-pro-01" = {
      cpus           = 4
      ram_mb         = 8192
      disk_gb        = 60
      ip_mgmt        = "100.75.9.130"
      ip_dmz         = "100.75.9.130"
      enable_lan_nic = false
      group          = "rancher_mgmt"
      roles          = ["management"]
    }
    "rke2-node-pro-01" = {
      cpus           = 4
      ram_mb         = 8192
      disk_gb        = 80
      ip_mgmt        = "100.75.9.131"
      ip_dmz         = "100.75.9.131"
      ip_lan         = "100.75.9.11"
      enable_lan_nic = true
      group          = "rke2_cluster"
      roles          = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-pro-02" = {
      cpus           = 4
      ram_mb         = 8192
      disk_gb        = 80
      ip_mgmt        = "100.75.9.132"
      ip_dmz         = "100.75.9.132"
      ip_lan         = "100.75.9.12"
      enable_lan_nic = true
      group          = "rke2_cluster"
      roles          = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-pro-03" = {
      cpus           = 4
      ram_mb         = 8192
      disk_gb        = 80
      ip_mgmt        = "100.75.9.133"
      ip_dmz         = "100.75.9.133"
      ip_lan         = "100.75.9.13"
      enable_lan_nic = true
      group          = "rke2_cluster"
      roles          = ["etcd", "controlplane", "worker"]
    }
  }
}
