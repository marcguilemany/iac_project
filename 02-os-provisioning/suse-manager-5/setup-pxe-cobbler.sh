#!/usr/bin/env bash
# ==============================================================================
# setup-pxe-cobbler.sh
# Configura Cobbler PXE/DHCP (/29) y registra el perfil AutoYaST en
# SUSE Manager 5.0 (contenedor `uyuni-server` vía `mgrctl term`).
#
# Uso en el servidor SUSE Manager 5.0:
#   ACTIVATION_KEY="1-sles16-rke2" DISTRO_NAME="sles16sp1-x86_64" ./setup-pxe-cobbler.sh
# ==============================================================================
set -euo pipefail

PROFILE_NAME="${PROFILE_NAME:-sles16sp1-rke2-ztp}"
DISTRO_NAME="${DISTRO_NAME:-sles16sp1-x86_64}"
ACTIVATION_KEY="${ACTIVATION_KEY:-1-sles16-rke2}"
AUTOYAST_FILE="${AUTOYAST_FILE:-/srv/www/htdocs/pub/autoyast-rke2.xml}"
PXE_SUBNET="${PXE_SUBNET:-192.168.56.8}"
PXE_NETMASK="${PXE_NETMASK:-255.255.255.248}"
PXE_ROUTER="${PXE_ROUTER:-192.168.56.9}"
PXE_RANGE_START="${PXE_RANGE_START:-192.168.56.10}"
PXE_RANGE_END="${PXE_RANGE_END:-192.168.56.14}"
SUMA_IP="${SUMA_IP:-192.168.56.9}"

if ! command -v mgrctl >/dev/null 2>&1; then
  echo "[ERROR] Este script debe ejecutarse en el host de SUSE Manager 5.0 (requiere 'mgrctl')." >&2
  exit 1
fi

echo "[INFO] Registrando perfil Cobbler '${PROFILE_NAME}' sobre distro '${DISTRO_NAME}'..."
mgrctl exec -- bash -euo pipefail -c "
  if cobbler profile list | grep -qx '   ${PROFILE_NAME}'; then
    cobbler profile edit \
      --name='${PROFILE_NAME}' \
      --distro='${DISTRO_NAME}' \
      --autoinstall='${AUTOYAST_FILE}' \
      --kopts='textmode=1 netsetup=dhcp' \
      --autoinstall-meta='redhat_management_key=${ACTIVATION_KEY}'
  else
    cobbler profile add \
      --name='${PROFILE_NAME}' \
      --distro='${DISTRO_NAME}' \
      --autoinstall='${AUTOYAST_FILE}' \
      --kopts='textmode=1 netsetup=dhcp' \
      --autoinstall-meta='redhat_management_key=${ACTIVATION_KEY}'
  fi

  cat <<'DHCP_EOF' > /etc/cobbler/dhcp.template
ddns-update-style interim;
allow booting;
allow bootp;
ignore client-updates;
set vendorclass = option vendor-class-identifier;

subnet ${PXE_SUBNET} netmask ${PXE_NETMASK} {
     option routers             ${PXE_ROUTER};
     option domain-name-servers ${SUMA_IP};
     option subnet-mask         ${PXE_NETMASK};
     range dynamic-bootp        ${PXE_RANGE_START} ${PXE_RANGE_END};
     default-lease-time         21600;
     max-lease-time             43200;
     next-server                ${SUMA_IP};
     filename                   \"grub/x86_64-efi/grub.efi\";
}
DHCP_EOF

  cobbler sync
"

echo "[OK] Perfil PXE '${PROFILE_NAME}' sincronizado en SUSE Manager 5.0 (subred /29: ${PXE_SUBNET}/${PXE_NETMASK})."
