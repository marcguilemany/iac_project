# ==============================================================================
# Variables del entorno PRE (KVM/libvirt)
# ==============================================================================

variable "libvirt_uri" {
  type    = string
  default = "qemu+ssh://root@kvm-pre.ejemplo.local/system"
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

variable "ssh_user" {
  type    = string
  default = "devops"
}

variable "vms" {
  description = "Máquinas pertenecientes al entorno PRE."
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
