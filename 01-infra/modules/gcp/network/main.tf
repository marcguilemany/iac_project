# ==============================================================================
# Módulo: gcp/network
# Crea las dos redes VPC (DMZ y LAN privada) simulando VLAN 1009 y VLAN 1008,
# junto con sus subredes y reglas de firewall para RKE2/Rancher y SAP B1.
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
  description = "Prefijo para los recursos de red en GCP."
  type        = string
  default     = "rke2"
}

variable "region" {
  description = "Región de GCP donde se crean las subredes."
  type        = string
}

variable "dmz_subnet_cidr" {
  description = "Rango CIDR de la subred DMZ (simula VLAN 1009 DMZ)."
  type        = string
  default     = "10.109.0.0/24"
}

variable "lan_subnet_cidr" {
  description = "Rango CIDR de la subred LAN privada (simula VLAN 1008 LAN)."
  type        = string
  default     = "10.108.0.0/24"
}

variable "admin_source_ranges" {
  description = "Rangos CIDR autorizados para SSH y API de Kubernetes/Rancher."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

# --- VPC DMZ (simula VLAN 1009 DMZ) ---
resource "google_compute_network" "vpc_dmz" {
  name                    = "${var.name_prefix}-vpc-dmz"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
}

resource "google_compute_subnetwork" "subnet_dmz" {
  name          = "${var.name_prefix}-subnet-dmz"
  ip_cidr_range = var.dmz_subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc_dmz.id
}

# Regla de entrada externa en DMZ (SSH, HTTP/HTTPS, K8s API, SAP B1 8443 y 50000)
resource "google_compute_firewall" "dmz_ingress" {
  name    = "${var.name_prefix}-dmz-allow-ingress"
  network = google_compute_network.vpc_dmz.name

  allow {
    protocol = "tcp"
    ports    = ["22", "80", "443", "6443", "8443", "50000"]
  }

  source_ranges = var.admin_source_ranges
  target_tags   = ["rke2-dmz"]
}

# Tráfico interno entre nodos en DMZ (etcd, Cilium VXLAN/Geneve, BGP/kubelet)
resource "google_compute_firewall" "dmz_internal" {
  name    = "${var.name_prefix}-dmz-allow-internal"
  network = google_compute_network.vpc_dmz.name

  allow {
    protocol = "tcp"
  }
  allow {
    protocol = "udp"
  }
  allow {
    protocol = "icmp"
  }

  source_ranges = [var.dmz_subnet_cidr]
}

# --- VPC LAN Privada (simula VLAN 1008 LAN) ---
resource "google_compute_network" "vpc_lan" {
  name                    = "${var.name_prefix}-vpc-lan"
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
}

resource "google_compute_subnetwork" "subnet_lan" {
  name          = "${var.name_prefix}-subnet-lan"
  ip_cidr_range = var.lan_subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc_lan.id
}

# Tráfico interno abierto en LAN privada entre nodos y hacia backends SAP B1
resource "google_compute_firewall" "lan_internal" {
  name    = "${var.name_prefix}-lan-allow-internal"
  network = google_compute_network.vpc_lan.name

  allow {
    protocol = "tcp"
  }
  allow {
    protocol = "udp"
  }
  allow {
    protocol = "icmp"
  }

  source_ranges = [var.lan_subnet_cidr]
}

# Acceso administrativo hacia rancher-mgmt-01 cuando expone IP efímera en vpc-lan
resource "google_compute_firewall" "lan_mgmt_access" {
  name    = "${var.name_prefix}-lan-allow-mgmt"
  network = google_compute_network.vpc_lan.name

  allow {
    protocol = "tcp"
    ports    = ["22", "80", "443", "6443"]
  }

  source_ranges = var.admin_source_ranges
  target_tags   = ["rancher-mgmt"]
}

output "vpc_dmz_id" {
  value = google_compute_network.vpc_dmz.id
}

output "subnet_dmz_id" {
  value = google_compute_subnetwork.subnet_dmz.id
}

output "vpc_lan_id" {
  value = google_compute_network.vpc_lan.id
}

output "subnet_lan_id" {
  value = google_compute_subnetwork.subnet_lan.id
}
