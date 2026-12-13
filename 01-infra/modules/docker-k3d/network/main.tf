# ==============================================================================
# Módulo: docker-k3d/network
# Crea y gestiona la red Docker compartida entre clústeres k3d.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

variable "network_name" {
  description = "Nombre de la red Docker."
  type        = string
  default     = "lab-net"
}

variable "network_cidr" {
  description = "Subred CIDR de la red Docker."
  type        = string
  default     = "172.28.0.0/16"
}

variable "network_gateway" {
  description = "Gateway de la red Docker."
  type        = string
  default     = "172.28.0.1"
}

resource "docker_network" "lab" {
  name   = var.network_name
  driver = "bridge"

  ipam_config {
    subnet  = var.network_cidr
    gateway = var.network_gateway
  }
}

output "network_name" {
  description = "Nombre de la red Docker creada."
  value       = docker_network.lab.name
}

output "network_id" {
  description = "ID interno de la red Docker."
  value       = docker_network.lab.id
}
