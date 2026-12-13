# ==============================================================================
# Módulo: kvm-libvirt/compute
# Crea los dominios QEMU/KVM consumiendo los outputs de `network`, `image`
# y `storage`.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.8"
    }
  }
}

variable "bridge_dmz" {
  description = "Bridge DMZ (output de kvm-libvirt/network)."
  type        = string
}

variable "bridge_lan" {
  description = "Bridge LAN (output de kvm-libvirt/network)."
  type        = string
}

variable "iso_path" {
  description = "Ruta opcional a ISO de arranque (output de kvm-libvirt/image)."
  type        = string
  default     = ""
}

variable "volume_ids" {
  description = "Mapa de IDs de volúmenes por VM (output de kvm-libvirt/storage)."
  type        = map(string)
}

variable "ssh_user" {
  description = "Usuario SSH por defecto."
  type        = string
  default     = "devops"
}

variable "vms" {
  description = "Definición de cómputo y red por máquina virtual."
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

resource "libvirt_domain" "vm" {
  for_each = var.vms

  name   = each.key
  vcpu   = each.value.cpus
  memory = each.value.ram_mb

  cpu {
    mode = "host-passthrough"
  }

  boot_device {
    dev = var.iso_path != "" ? ["cdrom", "hd"] : ["network", "hd"]
  }

  disk {
    volume_id = var.volume_ids[each.key]
  }

  dynamic "disk" {
    for_each = var.iso_path != "" ? [1] : []
    content {
      file = var.iso_path
    }
  }

  network_interface {
    bridge = var.bridge_dmz
    mac    = each.value.mac_dmz
  }

  dynamic "network_interface" {
    for_each = each.value.enable_lan_nic ? [1] : []
    content {
      bridge = var.bridge_lan
      mac    = each.value.mac_lan
    }
  }

  dynamic "xml" {
    for_each = each.value.trust_guest_rx_filters ? [1] : []
    content {
      xslt = file("${path.module}/trust-guest-rx-filters.xsl")
    }
  }

  console {
    type        = "pty"
    target_port = "0"
    target_type = "serial"
  }

  graphics {
    type        = "vnc"
    listen_type = "address"
    autoport    = true
  }
}

output "vms" {
  description = "Mapa de VMs aprovisionadas en KVM/libvirt."
  value = {
    for name, vm in var.vms : name => {
      name     = libvirt_domain.vm[name].name
      ip_mgmt  = vm.ip_mgmt
      ip_dmz   = vm.ip_dmz
      ip_lan   = vm.ip_lan
      mac_dmz  = vm.mac_dmz
      mac_lan  = vm.mac_lan
      group    = vm.group
      roles    = vm.roles
      ssh_user = var.ssh_user
    }
  }
}
