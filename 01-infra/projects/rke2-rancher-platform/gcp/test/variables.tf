# ==============================================================================
# Variables del proyecto rke2-rancher-platform (GCP - Entorno TEST)
# ==============================================================================

variable "gcp_project_id" {
  description = "ID del proyecto en Google Cloud Platform."
  type        = string
}

variable "gcp_region" {
  description = "Región de GCP (ej. europe-southwest1)."
  type        = string
  default     = "europe-southwest1"
}

variable "gcp_zone" {
  description = "Zona de GCP (ej. europe-southwest1-a)."
  type        = string
  default     = "europe-southwest1-a"
}

variable "name_prefix" {
  description = "Prefijo para las VPCs y reglas de firewall."
  type        = string
  default     = "rke2-test"
}

variable "dmz_subnet_cidr" {
  description = "Subred DMZ simulando VLAN 1009 DMZ."
  type        = string
  default     = "10.109.0.0/24"
}

variable "lan_subnet_cidr" {
  description = "Subred LAN privada simulando VLAN 1008 LAN."
  type        = string
  default     = "10.108.0.0/24"
}

variable "admin_source_ranges" {
  description = "Rangos CIDR autorizados para acceso externo (restringir a tu IP pública en pruebas reales)."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "image_project" {
  description = "Proyecto de imagen oficial en GCP (suse-cloud o opensuse-cloud)."
  type        = string
  default     = "suse-cloud"
}

variable "image_family" {
  description = "Familia de imagen oficial (sles-15-sp7 o opensuse-leap)."
  type        = string
  default     = "sles-15-sp7"
}

variable "boot_disk_type" {
  description = "Tipo de disco SSD de arranque en GCP."
  type        = string
  default     = "pd-ssd"
}

variable "ssh_user" {
  description = "Usuario SSH inyectado en metadata.ssh-keys."
  type        = string
  default     = "devops"
}

variable "ssh_public_key" {
  description = "Clave pública SSH literal (opcional; si está vacía se lee ssh_public_key_path)."
  type        = string
  default     = ""
}

variable "ssh_public_key_path" {
  description = "Ruta local a la clave pública SSH."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "vms" {
  description = "Topología de 4 nodos (1 Rancher Management + 3 RKE2 HA dual-NIC)."
  type = map(object({
    machine_type       = string
    disk_gb            = number
    primary_network    = optional(string, "dmz")
    enable_lan_nic     = optional(bool, false)
    ip_dmz             = optional(string, "")
    ip_lan             = optional(string, "")
    assign_external_ip = optional(bool, true)
    can_ip_forward     = optional(bool, false)
    tags               = optional(list(string), [])
    group              = optional(string, "nodes")
    roles              = optional(list(string), [])
  }))

  default = {
    "rancher-mgmt-test-01" = {
      machine_type       = "e2-standard-2"
      disk_gb            = 40
      primary_network    = "lan"
      enable_lan_nic     = false
      ip_lan             = "10.108.0.10"
      assign_external_ip = true
      can_ip_forward     = false
      tags               = ["rancher-mgmt"]
      group              = "rancher_mgmt"
      roles              = ["management"]
    }
    "rke2-node-test-01" = {
      machine_type       = "e2-standard-2"
      disk_gb            = 50
      primary_network    = "dmz"
      enable_lan_nic     = true
      ip_dmz             = "10.109.0.11"
      ip_lan             = "10.108.0.11"
      assign_external_ip = true
      can_ip_forward     = true
      tags               = ["rke2-dmz", "rke2-node"]
      group              = "rke2_cluster"
      roles              = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-test-02" = {
      machine_type       = "e2-standard-2"
      disk_gb            = 50
      primary_network    = "dmz"
      enable_lan_nic     = true
      ip_dmz             = "10.109.0.12"
      ip_lan             = "10.108.0.12"
      assign_external_ip = true
      can_ip_forward     = true
      tags               = ["rke2-dmz", "rke2-node"]
      group              = "rke2_cluster"
      roles              = ["etcd", "controlplane", "worker"]
    }
    "rke2-node-test-03" = {
      machine_type       = "e2-standard-2"
      disk_gb            = 50
      primary_network    = "dmz"
      enable_lan_nic     = true
      ip_dmz             = "10.109.0.13"
      ip_lan             = "10.108.0.13"
      assign_external_ip = true
      can_ip_forward     = true
      tags               = ["rke2-dmz", "rke2-node"]
      group              = "rke2_cluster"
      roles              = ["etcd", "controlplane", "worker"]
    }
  }
}
