# ==============================================================================
# Módulo Stack: docker-k3d/stack
# Orquestador único que ensambla internamente:
#   ../network + ../image -> ../compute
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"
}

variable "network_name" {
  type    = string
  default = "lab-net"
}

variable "network_cidr" {
  type    = string
  default = "172.28.0.0/16"
}

variable "network_gateway" {
  type    = string
  default = "172.28.0.1"
}

variable "k3s_image" {
  type    = string
  default = "rancher/k3s:v1.31.4-k3s1"
}

variable "clusters" {
  description = "Mapa de clústeres k3d a desplegar."
  type = map(object({
    servers         = number
    agents          = number
    ports           = optional(list(string), [])
    k3s_args        = optional(list(string), [])
    kubeconfig_path = string
  }))
}

module "network" {
  source = "../network"

  network_name    = var.network_name
  network_cidr    = var.network_cidr
  network_gateway = var.network_gateway
}

module "image" {
  source = "../image"

  k3s_image = var.k3s_image
}

module "compute" {
  source = "../compute"

  network_name = module.network.network_name
  k3s_image    = module.image.k3s_image
  clusters     = var.clusters
}

output "network_name" {
  value = module.network.network_name
}

output "clusters" {
  value = module.compute.clusters
}
