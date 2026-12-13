#!/usr/bin/env bash
# ==============================================================================
# inspect-cluster.sh
# Inspecciona un contenedor k3d en Docker para obtener su IP y MAC reales.
# ==============================================================================

set -euo pipefail

INPUT_JSON="$(cat)"

NETWORK_NAME="$(echo "${INPUT_JSON}" | jq -r '.network_name')"
CONTAINER_NAME="$(echo "${INPUT_JSON}" | jq -r '.container_name')"
FALLBACK_IP="$(echo "${INPUT_JSON}" | jq -r '.fallback_ip // "172.28.0.10"')"
FALLBACK_MAC="$(echo "${INPUT_JSON}" | jq -r '.fallback_mac // "02:42:ac:1c:00:10"')"

IP_ADDR="${FALLBACK_IP}"
MAC_ADDR="${FALLBACK_MAC}"

if docker inspect "${CONTAINER_NAME}" >/dev/null 2>&1; then
  FOUND_IP="$(docker inspect -f "{{with index .NetworkSettings.Networks \"${NETWORK_NAME}\"}}{{.IPAddress}}{{end}}" "${CONTAINER_NAME}" 2>/dev/null || true)"
  FOUND_MAC="$(docker inspect -f "{{with index .NetworkSettings.Networks \"${NETWORK_NAME}\"}}{{.MacAddress}}{{end}}" "${CONTAINER_NAME}" 2>/dev/null || true)"
  [[ -n "${FOUND_IP}" ]] && IP_ADDR="${FOUND_IP}"
  [[ -n "${FOUND_MAC}" ]] && MAC_ADDR="${FOUND_MAC}"
fi

jq -n --arg ip "${IP_ADDR}" --arg mac "${MAC_ADDR}" '{ ip: $ip, mac: $mac }'
