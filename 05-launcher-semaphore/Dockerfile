# ==============================================================================
# Imagen extendida de Semaphore UI con herramientas IaC listas para usar:
# OpenTofu (tofu + alias terraform), Ansible (ansible-playbook), kubectl y jq.
# ==============================================================================
FROM semaphoreui/semaphore:latest

ARG TOFU_VERSION=1.8.8
ARG KUBECTL_VERSION=1.31.4
ARG HELM_VERSION=3.16.4
ARG TARGETARCH=amd64

USER root

# Dependencias base, Ansible, openssl y utilidades requeridas por los wrappers IaC
RUN apk add --no-cache \
      ansible \
      bash \
      ca-certificates \
      curl \
      git \
      jq \
      openssh-client \
      openssl \
      python3 \
      tar \
      unzip \
    && rm -rf /var/cache/apk/*

# Instalar OpenTofu (binario oficial) y crear alias `terraform` -> `tofu`
RUN curl -fsSL "https://github.com/opentofu/opentofu/releases/download/v${TOFU_VERSION}/tofu_${TOFU_VERSION}_linux_${TARGETARCH}.zip" -o /tmp/tofu.zip \
    && unzip -oq /tmp/tofu.zip tofu -d /usr/local/bin \
    && chmod +x /usr/local/bin/tofu \
    && ln -sf /usr/local/bin/tofu /usr/local/bin/terraform \
    && rm -f /tmp/tofu.zip

# Instalar kubectl
RUN curl -fsSL "https://dl.k8s.io/release/v${KUBECTL_VERSION}/bin/linux/${TARGETARCH}/kubectl" -o /usr/local/bin/kubectl \
    && chmod +x /usr/local/bin/kubectl

# Instalar Helm 3 para despliegues rápidos de Tenants/Pods desde Semaphore UI
RUN curl -fsSL "https://get.helm.sh/helm-v${HELM_VERSION}-linux-${TARGETARCH}.tar.gz" -o /tmp/helm.tgz \
    && tar -xzf /tmp/helm.tgz -C /tmp \
    && mv "/tmp/linux-${TARGETARCH}/helm" /usr/local/bin/helm \
    && chmod +x /usr/local/bin/helm \
    && rm -rf /tmp/helm.tgz "/tmp/linux-${TARGETARCH}"

# Instalar wrapper SSH de VBoxManage para operar VirtualBox en el host WSL2/Windows
COPY scripts/vboxmanage-ssh-wrapper.sh /usr/local/bin/VBoxManage
RUN chmod +x /usr/local/bin/VBoxManage

# Directorios de trabajo y datos con permisos para el usuario de Semaphore
RUN mkdir -p /var/lib/semaphore /workspace/rke2-rancher-platform /home/semaphore/.ssh \
    && chown -R 1001:0 /var/lib/semaphore /home/semaphore/.ssh

USER 1001
WORKDIR /workspace/rke2-rancher-platform
