# ==============================================================================
# Módulo: docker-k3d/compute
# Crea clústeres k3d sobre la red de `docker-k3d/network` usando la imagen de
# `docker-k3d/image` y exporta los kubeconfigs.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2.3"
    }
  }
}

variable "network_name" {
  description = "Nombre de la red Docker (output de docker-k3d/network)."
  type        = string
}

variable "k3s_image" {
  description = "Imagen k3s (output de docker-k3d/image)."
  type        = string
}

variable "clusters" {
  description = "Mapa genérico de clústeres k3d a desplegar."
  type = map(object({
    servers         = number
    agents          = number
    ports           = optional(list(string), [])
    k3s_args        = optional(list(string), [])
    kubeconfig_path = string
  }))
}

resource "null_resource" "cluster" {
  for_each = var.clusters

  triggers = {
    cluster_name    = each.key
    network_name    = var.network_name
    k3s_image       = var.k3s_image
    servers         = tostring(each.value.servers)
    agents          = tostring(each.value.agents)
    ports_flags     = join(" ", [for p in each.value.ports : "--port ${p}"])
    k3s_args_flags  = join(" ", [for a in each.value.k3s_args : "--k3s-arg '${a}'"])
    kubeconfig_path = each.value.kubeconfig_path
  }

  provisioner "local-exec" {
    interpreter = ["bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      if ! command -v k3d >/dev/null 2>&1; then
        echo "[ERROR] No se encontró 'k3d' en el PATH. Instálalo desde https://k3d.io" >&2
        exit 1
      fi

      mkdir -p "$(dirname "${self.triggers.kubeconfig_path}")"

      if ! k3d cluster list --no-headers | awk '{print $1}' | grep -qx "${self.triggers.cluster_name}"; then
        eval k3d cluster create "${self.triggers.cluster_name}" \
          --image "${self.triggers.k3s_image}" \
          --servers "${self.triggers.servers}" \
          --agents "${self.triggers.agents}" \
          --network "${self.triggers.network_name}" \
          ${self.triggers.ports_flags} \
          ${self.triggers.k3s_args_flags} \
          --wait
      else
        echo "[INFO] El clúster k3d '${self.triggers.cluster_name}' ya existe."
      fi

      k3d kubeconfig get "${self.triggers.cluster_name}" > "${self.triggers.kubeconfig_path}"
      chmod 600 "${self.triggers.kubeconfig_path}"
    EOT
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      if command -v k3d >/dev/null 2>&1; then
        k3d cluster delete "${self.triggers.cluster_name}" || true
      fi
      rm -f "${self.triggers.kubeconfig_path}"
    EOT
  }
}

data "external" "server_node" {
  for_each   = var.clusters
  depends_on = [null_resource.cluster]

  program = ["bash", "${path.module}/scripts/inspect-cluster.sh"]

  query = {
    network_name   = var.network_name
    container_name = "k3d-${each.key}-server-0"
    fallback_ip    = "172.28.0.10"
    fallback_mac   = "02:42:ac:1c:00:10"
  }
}

output "clusters" {
  description = "Mapa de clústeres k3d desplegados con kubeconfig, IP y MAC."
  value = {
    for name, cfg in var.clusters : name => {
      name            = name
      kubeconfig_path = cfg.kubeconfig_path
      servers         = cfg.servers
      agents          = cfg.agents
      server_ip       = data.external.server_node[name].result.ip
      server_mac      = data.external.server_node[name].result.mac
    }
  }
}
