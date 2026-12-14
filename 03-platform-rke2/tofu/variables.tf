# ==============================================================================
# Variables de Fase 3 (`03-platform-rke2/tofu/`)
# ==============================================================================

variable "rancher_api_url" {
  description = "URL HTTPS del servidor Rancher Management (ej. https://rancher.192.168.56.10.sslip.io)."
  type        = string
}

variable "rancher_token_key" {
  description = "Token de API Bearer de Rancher."
  type        = string
  sensitive   = true
}

variable "rancher_insecure" {
  description = "Omitir validación TLS en laboratorios con certificados autofirmados."
  type        = bool
  default     = true
}

variable "cluster_name" {
  description = "Nombre del clúster RKE2 gestionado por Rancher."
  type        = string
  default     = "rke2-prod-cluster"
}

variable "cluster_region" {
  description = "Región/CPD del clúster para selección de tenants en Fleet ('europa' o 'usa')."
  type        = string
  default     = "europa"
}

variable "environment" {
  description = "Etiqueta de entorno (test, pre, pro)."
  type        = string
  default     = "test"
}

variable "kubernetes_version" {
  description = "Versión de RKE2 a desplegar en el clúster."
  type        = string
  default     = "v1.31.4+rke2r1"
}

variable "fleet_gitrepo_name" {
  description = "Nombre del recurso GitRepo en Rancher Fleet."
  type        = string
  default     = "sap-b1-reverse-proxy"
}

variable "gitea_repo_url" {
  description = "URL del repositorio GitOps en Gitea que contiene 04-product-workloads/."
  type        = string
  default     = "https://gitea.local/platform/rke2-rancher-platform.git"
}

variable "gitea_branch" {
  description = "Rama del repositorio GitOps vigilada por Rancher Fleet."
  type        = string
  default     = "main"
}

variable "gitea_insecure_skip_tls" {
  description = "Permitir certificados autofirmados en el servidor Gitea de laboratorio."
  type        = bool
  default     = true
}

variable "rancher_mgmt_kubeconfig" {
  description = "Ruta al kubeconfig del nodo Rancher Management para aplicar el GitRepo de Fleet."
  type        = string
  default     = ""
}

variable "apply_fleet_gitrepo" {
  description = "Si es true y rancher_mgmt_kubeconfig está definido, aplica el GitRepo en Rancher Fleet."
  type        = bool
  default     = true
}
