# ==============================================================================
# Variables del entorno PRO (VMware vSphere)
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
  description = "Máquinas pertenecientes al entorno PRO."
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
