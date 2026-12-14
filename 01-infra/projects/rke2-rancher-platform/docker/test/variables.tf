# ==============================================================================
# Variables del proyecto rke2-rancher-platform (Entorno TEST-K3D)
# ==============================================================================

variable "docker_host" {
  type    = string
  default = "unix:///var/run/docker.sock"
}

variable "network_name" {
  type    = string
  default = "rancher-test-net"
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

variable "ssh_user" {
  type    = string
  default = "devops"
}
