# ==============================================================================
# Proyecto: rke2-rancher-platform | Proveedor: Docker/k3d | Entorno: TEST (Docker/k3d rápido)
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

provider "docker" {
  host = var.docker_host
}

locals {
  kubeconfig_dir = abspath("${path.module}/../../../../../03-platform-rke2/kubeconfigs")
}

module "stack" {
  source = "../../../../modules/docker-k3d/stack"

  network_name    = var.network_name
  network_cidr    = var.network_cidr
  network_gateway = var.network_gateway
  k3s_image       = var.k3s_image

  clusters = {
    "rancher-mgmt-test" = {
      servers         = 1
      agents          = 0
      ports           = ["8080:80@loadbalancer", "8443:443@loadbalancer"]
      k3s_args        = []
      kubeconfig_path = "${local.kubeconfig_dir}/mgmt-test.yaml"
    }
    "rke2-workload-test" = {
      servers         = 1
      agents          = 3
      ports           = []
      k3s_args        = ["--disable=servicelb@server:*", "--disable=traefik@server:*"]
      kubeconfig_path = "${local.kubeconfig_dir}/workload-test.yaml"
    }
  }
}
