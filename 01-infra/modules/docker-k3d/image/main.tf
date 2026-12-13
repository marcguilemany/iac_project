# ==============================================================================
# Módulo: docker-k3d/image
# Centraliza la imagen de contenedor k3s utilizada por los clústeres k3d.
# ==============================================================================

terraform {
  required_version = ">= 1.6.0"
}

variable "k3s_image" {
  description = "Imagen de contenedor k3s (ej. rancher/k3s:v1.31.4-k3s1)."
  type        = string
  default     = "rancher/k3s:v1.31.4-k3s1"
}

output "k3s_image" {
  description = "Referencia de imagen k3s seleccionada."
  value       = var.k3s_image
}
