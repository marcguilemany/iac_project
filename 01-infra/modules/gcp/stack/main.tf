# ==============================================================================
# Módulo Stack: gcp/stack
# Orquestador único que ensambla internamente los módulos atómicos:
#   ../network + ../image + ../storage -> ../compute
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

variable "name_prefix" {
  type    = string
  default = "rke2"
}

variable "region" {
  type = string
}

variable "zone" {
  type = string
}

variable "dmz_subnet_cidr" {
  type    = string
  default = "10.109.0.0/24"
}

variable "lan_subnet_cidr" {
  type    = string
  default = "10.108.0.0/24"
}

variable "admin_source_ranges" {
  type    = list(string)
  default = ["0.0.0.0/0"]
}

variable "image_project" {
  type    = string
  default = "suse-cloud"
}

variable "image_family" {
  type    = string
  default = "sles-15-sp7"
}

variable "boot_disk_type" {
  type    = string
  default = "pd-ssd"
}

variable "ssh_user" {
  type    = string
  default = "devops"
}

variable "ssh_public_key" {
  type    = string
  default = ""
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/id_ed25519.pub"
}

variable "vms" {
  description = "Mapa de VMs a aprovisionar en Google Cloud Platform."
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
}

module "network" {
  source = "../network"

  name_prefix         = var.name_prefix
  region              = var.region
  dmz_subnet_cidr     = var.dmz_subnet_cidr
  lan_subnet_cidr     = var.lan_subnet_cidr
  admin_source_ranges = var.admin_source_ranges
}

module "image" {
  source = "../image"

  image_project = var.image_project
  image_family  = var.image_family
}

module "storage" {
  source = "../storage"

  boot_disk_type = var.boot_disk_type
  vms = {
    for name, vm in var.vms : name => {
      disk_gb = vm.disk_gb
    }
  }
}

module "compute" {
  source = "../compute"

  zone                = var.zone
  subnet_dmz_id       = module.network.subnet_dmz_id
  subnet_lan_id       = module.network.subnet_lan_id
  image_self_link     = module.image.image_self_link
  disk_config         = module.storage.disk_config
  ssh_user            = var.ssh_user
  ssh_public_key      = var.ssh_public_key
  ssh_public_key_path = var.ssh_public_key_path
  vms                 = var.vms
}

output "vms" {
  value = module.compute.vms
}

output "networks" {
  value = {
    vpc_dmz_id    = module.network.vpc_dmz_id
    subnet_dmz_id = module.network.subnet_dmz_id
    vpc_lan_id    = module.network.vpc_lan_id
    subnet_lan_id = module.network.subnet_lan_id
  }
}
