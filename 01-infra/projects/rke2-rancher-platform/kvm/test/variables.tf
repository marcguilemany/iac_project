# ==============================================================================
# Variables del proyecto rke2-rancher-platform (KVM/libvirt - Entorno TEST - KVM/libvirt)
# ==============================================================================

variable "libvirt_uri" {
  type    = string
  default = "qemu+ssh://root@kvm-test.ejemplo.local/system"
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
  description = "Máquinas del entorno TEST (1 nodo gestión Rancher + 3 nodos RKE2 HA)."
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

  default = {
    "rancher-mgmt-test-01" = {
      cpus                   = 2
      ram_mb                 = 4096
      disk_gb                = 40
      ip_mgmt                = "10.10.9.130"
      ip_dmz                 = "10.10.9.130"
      mac_dmz                = "52:54:00:10:00:10"
      enable_lan_nic         = false
      trust_guest_rx_filters = false
      group                  = "rancher_mgmt"
      roles                  = ["management"]
    }
    "rke2-node-test-01" = {
      cpus                   = 2
      ram_mb                 = 4096
      disk_gb                = 50
      ip_mgmt                = "10.10.9.131"
      ip_dmz                 = "10.10.9.131"
      ip_lan                 = "10.10.9.11"
      mac_dmz                = "52:54:00:10:00:11"
      mac_lan                = "52:54:00:11:00:11"
      enable_lan_nic         = true
      trust_guest_rx_filters = true
      group                  = "rke2_cluster"
      roles                  = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-test-02" = {
      cpus                   = 2
      ram_mb                 = 4096
      disk_gb                = 50
      ip_mgmt                = "10.10.9.132"
      ip_dmz                 = "10.10.9.132"
      ip_lan                 = "10.10.9.12"
      mac_dmz                = "52:54:00:10:00:12"
      mac_lan                = "52:54:00:11:00:12"
      enable_lan_nic         = true
      trust_guest_rx_filters = true
      group                  = "rke2_cluster"
      roles                  = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-test-03" = {
      cpus                   = 2
      ram_mb                 = 4096
      disk_gb                = 50
      ip_mgmt                = "10.10.9.133"
      ip_dmz                 = "10.10.9.133"
      ip_lan                 = "10.10.9.13"
      mac_dmz                = "52:54:00:10:00:13"
      mac_lan                = "52:54:00:11:00:13"
      enable_lan_nic         = true
      trust_guest_rx_filters = true
      group                  = "rke2_cluster"
      roles                  = ["etcd", "controlplane", "worker"]
    }
  }
}
