# ==============================================================================
# Variables del entorno TEST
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
  description = "Máquinas pertenecientes al entorno TEST."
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
