# ==============================================================================
# Módulo: gcp/compute
# Aprovisiona las instancias `google_compute_instance` conectadas a vpc-dmz
# y/o vpc-lan, con inyección de clave SSH en metadata y `can_ip_forward`.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

variable "zone" {
  description = "Zona de GCP donde se despliegan las VMs (ej. europe-southwest1-a)."
  type        = string
}

variable "subnet_dmz_id" {
  description = "ID de la subred DMZ (output de gcp/network)."
  type        = string
}

variable "subnet_lan_id" {
  description = "ID de la subred LAN privada (output de gcp/network)."
  type        = string
}

variable "image_self_link" {
  description = "Self-link de la imagen SLES/openSUSE (output de gcp/image)."
  type        = string
}

variable "disk_config" {
  description = "Mapa de configuración de disco boot por VM (output de gcp/storage)."
  type = map(object({
    size_gb = number
    type    = string
  }))
}

variable "ssh_user" {
  description = "Usuario SSH a inyectar en metadata.ssh-keys."
  type        = string
  default     = "devops"
}

variable "ssh_public_key" {
  description = "Contenido literal de la clave pública SSH. Si está vacío, se lee de ssh_public_key_path."
  type        = string
  default     = ""
}

variable "ssh_public_key_path" {
  description = "Ruta local a la clave pública SSH (ej. ~/.ssh/id_ed25519.pub)."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "vms" {
  description = "Definición de cómputo y red por máquina virtual en GCP."
  type = map(object({
    machine_type       = string
    disk_gb            = number
    primary_network    = optional(string, "dmz") # "dmz" o "lan"
    enable_lan_nic     = optional(bool, false)   # segunda NIC en vpc-lan (cuando primary_network == "dmz")
    ip_dmz             = optional(string, "")
    ip_lan             = optional(string, "")
    assign_external_ip = optional(bool, true)
    can_ip_forward     = optional(bool, false)
    tags               = optional(list(string), [])
    group              = optional(string, "nodes")
    roles              = optional(list(string), [])
  }))
}

locals {
  resolved_ssh_public_key = trimspace(
    var.ssh_public_key != ""
    ? var.ssh_public_key
    : (fileexists(pathexpand(var.ssh_public_key_path)) ? file(pathexpand(var.ssh_public_key_path)) : "")
  )
}

resource "google_compute_instance" "vm" {
  for_each = var.vms

  name           = each.key
  machine_type   = each.value.machine_type
  zone           = var.zone
  can_ip_forward = each.value.can_ip_forward
  tags           = each.value.tags

  boot_disk {
    initialize_params {
      image = var.image_self_link
      size  = var.disk_config[each.key].size_gb
      type  = var.disk_config[each.key].type
    }
  }

  # nic0: vpc-dmz (nodos RKE2) o vpc-lan (rancher-mgmt-01)
  network_interface {
    subnetwork = each.value.primary_network == "lan" ? var.subnet_lan_id : var.subnet_dmz_id
    network_ip = each.value.primary_network == "lan" ? (each.value.ip_lan != "" ? each.value.ip_lan : null) : (each.value.ip_dmz != "" ? each.value.ip_dmz : null)

    dynamic "access_config" {
      for_each = each.value.assign_external_ip ? [1] : []
      content {}
    }
  }

  # nic1: segunda interfaz en vpc-lan para los 3 nodos RKE2
  dynamic "network_interface" {
    for_each = each.value.enable_lan_nic && each.value.primary_network == "dmz" ? [1] : []
    content {
      subnetwork = var.subnet_lan_id
      network_ip = each.value.ip_lan != "" ? each.value.ip_lan : null
    }
  }

  metadata = local.resolved_ssh_public_key != "" ? {
    ssh-keys = "${var.ssh_user}:${local.resolved_ssh_public_key}"
  } : {}

  allow_stopping_for_update = true
}

output "vms" {
  description = "Contrato normalizado de VMs aprovisionadas en GCP."
  value = {
    for name, inst in google_compute_instance.vm : name => {
      name = name
      # Si tiene IP externa efímera se usa para acceso directo desde WSL2/Semaphore; si no, su IP privada
      ip_mgmt = try(inst.network_interface[0].access_config[0].nat_ip, inst.network_interface[0].network_ip)
      ip_dmz  = var.vms[name].primary_network == "dmz" ? inst.network_interface[0].network_ip : ""
      ip_lan = (
        var.vms[name].primary_network == "lan"
        ? inst.network_interface[0].network_ip
        : (length(inst.network_interface) > 1 ? inst.network_interface[1].network_ip : "")
      )
      external_ip = try(inst.network_interface[0].access_config[0].nat_ip, "")
      mac_dmz     = ""
      mac_lan     = ""
      ssh_user    = var.ssh_user
      group       = var.vms[name].group
      roles       = var.vms[name].roles
    }
  }
}
