# ==============================================================================
# Fase 3 — OpenTofu: Clúster RKE2 HA (Multus + Cilium) y GitRepo de Rancher Fleet
# ==============================================================================
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    rancher2 = {
      source  = "rancher/rancher2"
      version = "~> 5.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }
  }
}

provider "rancher2" {
  api_url   = var.rancher_api_url
  token_key = var.rancher_token_key
  insecure  = var.rancher_insecure
}

# Clúster RKE2 de 3 nodos HA con Multus + Cilium (eBPF) y kube-proxy deshabilitado
resource "rancher2_cluster_v2" "rke2_prod" {
  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version
  labels = {
    "platform.sap-b1/role"   = "reverse-proxy"
    "platform.sap-b1/region" = var.cluster_region
    "env"                    = var.environment
  }

  rke_config {
    machine_global_config = yamlencode({
      cni                  = "multus,cilium"
      disable-kube-proxy   = true
      etcd-expose-metrics  = false
      write-kubeconfig-mode = "0600"
    })

    chart_values = yamlencode({
      rke2-cilium = {
        kubeProxyReplacement = true
        k8sServiceHost       = "127.0.0.1"
        k8sServicePort       = 6443
        cni = {
          chainingMode = "none"
          exclusive    = false
        }
      }
    })
  }
}

# Manifiesto GitRepo de Rancher Fleet apuntando a Gitea (Capa de Producto — Fase 4)
locals {
  fleet_gitrepo_yaml = yamlencode({
    apiVersion = "fleet.cattle.io/v1alpha1"
    kind       = "GitRepo"
    metadata = {
      name      = var.fleet_gitrepo_name
      namespace = "fleet-default"
    }
    spec = {
      repo                  = var.gitea_repo_url
      branch                = var.gitea_branch
      insecureSkipTLSVerify = var.gitea_insecure_skip_tls
      paths = [
        "04-product-workloads/infrastructure/metallb",
        "04-product-workloads/infrastructure/multus",
        "04-product-workloads/tenants/${var.cluster_region}"
      ]
      targets = [
        {
          name = var.cluster_name
          clusterSelector = {
            matchLabels = {
              "platform.sap-b1/role"   = "reverse-proxy"
              "platform.sap-b1/region" = var.cluster_region
            }
          }
        }
      ]
    }
  })
}

resource "local_file" "fleet_gitrepo_manifest" {
  filename = "${path.module}/generated/fleet-gitrepo-${var.cluster_region}.yaml"
  content  = local.fleet_gitrepo_yaml
}

resource "null_resource" "apply_fleet_gitrepo" {
  count = var.apply_fleet_gitrepo && var.rancher_mgmt_kubeconfig != "" ? 1 : 0

  triggers = {
    manifest_sha256 = sha256(local.fleet_gitrepo_yaml)
    kubeconfig      = var.rancher_mgmt_kubeconfig
  }

  provisioner "local-exec" {
    interpreter = ["bash", "-euo", "pipefail", "-c"]
    command     = <<-EOT
      kubectl --kubeconfig "${self.triggers.kubeconfig}" --insecure-skip-tls-verify apply -f "${local_file.fleet_gitrepo_manifest.filename}"
    EOT
  }

  depends_on = [
    rancher2_cluster_v2.rke2_prod,
    local_file.fleet_gitrepo_manifest
  ]
}
